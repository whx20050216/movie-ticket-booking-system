-- =====================================================================
-- 电影院订票系统 建库脚本（DOC-004 §5 cinema.sql）
-- 库名 cinema，字符集 utf8mb4，引擎 InnoDB
-- 初始数据：11 部电影、2 个影厅、未来 7 天共 49 个场次及全部座位行
-- 不创建登录用户；首次管理员由后端通过环境变量安全初始化
-- 仅用于全新初始化：数据库已存在时立即失败，不会清空或修改现有数据
-- =====================================================================

CREATE DATABASE cinema DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE cinema;

-- ---------------------------------------------------------------------
-- 1. 用户表
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS user (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  username VARCHAR(32) NOT NULL UNIQUE,
  password VARCHAR(100) NOT NULL,
  nickname VARCHAR(32) DEFAULT NULL,
  phone VARCHAR(20) DEFAULT NULL,
  email VARCHAR(64) DEFAULT NULL,
  role VARCHAR(10) NOT NULL DEFAULT 'USER',
  status TINYINT NOT NULL DEFAULT 1,
  token_version BIGINT NOT NULL DEFAULT 0,
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_user_role CHECK (role IN ('USER', 'ADMIN')),
  CONSTRAINT chk_user_status CHECK (status IN (0, 1)),
  CONSTRAINT chk_user_token_version CHECK (token_version >= 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. 电影表
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS movie (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  title VARCHAR(64) NOT NULL,
  poster VARCHAR(255) DEFAULT NULL,
  synopsis TEXT DEFAULT NULL,
  director VARCHAR(64) DEFAULT NULL,
  actors VARCHAR(255) DEFAULT NULL,
  duration INT NOT NULL,
  genre VARCHAR(32) DEFAULT NULL,
  release_date DATE DEFAULT NULL,
  rating DECIMAL(3,1) DEFAULT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'UPCOMING',
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_movie_duration CHECK (duration > 0),
  CONSTRAINT chk_movie_rating CHECK (rating IS NULL OR rating BETWEEN 0 AND 10),
  CONSTRAINT chk_movie_status CHECK (status IN ('UPCOMING', 'SHOWING', 'OFF'))
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. 影厅表
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS hall (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(32) NOT NULL UNIQUE,
  `rows` INT NOT NULL,
  `cols` INT NOT NULL,
  CONSTRAINT chk_hall_rows CHECK (`rows` > 0),
  CONSTRAINT chk_hall_cols CHECK (`cols` > 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. 排期表
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS schedule (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  movie_id BIGINT NOT NULL,
  hall_id BIGINT NOT NULL,
  show_date DATE NOT NULL,
  start_time TIME NOT NULL,
  price DECIMAL(8,2) NOT NULL,
  status TINYINT NOT NULL DEFAULT 1,
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uk_hall_date_start (hall_id, show_date, start_time),
  KEY idx_movie_date (movie_id, show_date),
  CONSTRAINT chk_schedule_price CHECK (price > 0),
  CONSTRAINT chk_schedule_status CHECK (status IN (0, 1)),
  CONSTRAINT fk_schedule_movie FOREIGN KEY (movie_id) REFERENCES movie (id) ON DELETE RESTRICT,
  CONSTRAINT fk_schedule_hall FOREIGN KEY (hall_id) REFERENCES hall (id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. 场次座位状态表（并发控制核心，联合唯一键）
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS schedule_seat (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  schedule_id BIGINT NOT NULL,
  row_no INT NOT NULL,
  col_no INT NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'AVAILABLE',
  lock_expire_time DATETIME DEFAULT NULL,
  UNIQUE KEY uk_sched_seat (schedule_id, row_no, col_no),
  CONSTRAINT chk_schedule_seat_coords CHECK (row_no > 0 AND col_no > 0),
  CONSTRAINT chk_schedule_seat_status CHECK (status IN ('AVAILABLE', 'LOCKED', 'SOLD')),
  CONSTRAINT fk_schedule_seat_schedule FOREIGN KEY (schedule_id) REFERENCES schedule (id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. 订单表（order 为 SQL 关键字，表名必须反引号）
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `order` (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_no VARCHAR(32) NOT NULL UNIQUE,
  user_id BIGINT NOT NULL,
  schedule_id BIGINT NOT NULL,
  total_price DECIMAL(10,2) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'PENDING',
  expire_time DATETIME NOT NULL,
  operator VARCHAR(32) DEFAULT NULL,
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  update_time DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_user_status (user_id, status),
  KEY idx_status_expire_id (status, expire_time, id),
  KEY idx_order_schedule_status (schedule_id, status),
  CONSTRAINT chk_order_total_price CHECK (total_price >= 0),
  CONSTRAINT chk_order_status CHECK (status IN ('PENDING', 'PAID', 'CANCELLED', 'REFUNDED')),
  CONSTRAINT fk_order_user FOREIGN KEY (user_id) REFERENCES user (id) ON DELETE RESTRICT,
  CONSTRAINT fk_order_schedule FOREIGN KEY (schedule_id) REFERENCES schedule (id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. 订单明细表
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS order_item (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id BIGINT NOT NULL,
  row_no INT NOT NULL,
  col_no INT NOT NULL,
  price DECIMAL(8,2) NOT NULL,
  UNIQUE KEY uk_order_item_coord (order_id, row_no, col_no),
  CONSTRAINT chk_order_item_coords CHECK (row_no > 0 AND col_no > 0),
  CONSTRAINT chk_order_item_price CHECK (price >= 0),
  CONSTRAINT fk_order_item_order FOREIGN KEY (order_id) REFERENCES `order` (id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- =====================================================================
-- 初始数据
-- =====================================================================

-- 5+6 部电影（9 部在映 + 1 部即将上映 + 1 部已下架）
INSERT INTO movie (title, poster, synopsis, director, actors, duration, genre, release_date, rating, status) VALUES
('星际穿越', 'https://picsum.photos/seed/interstellar/300/420',
 '一队探险家穿越虫洞，为人类寻找新家园的史诗旅程。',
 '克里斯托弗·诺兰', '马修·麦康纳, 安妮·海瑟薇, 杰西卡·查斯坦', 169, '科幻/冒险', '2014-11-12', 9.3, 'SHOWING'),
('流浪地球2', 'https://picsum.photos/seed/wandering2/300/420',
 '太阳危机迫在眉睫，人类启动"移山计划"，试图带着地球逃离太阳系。',
 '郭帆', '吴京, 刘德华, 李雪健', 173, '科幻/灾难', '2023-01-22', 8.3, 'SHOWING'),
('满江红', 'https://picsum.photos/seed/manjianghong/300/420',
 '南宋绍兴年间，一场扑朔迷离的迷局在相府深处展开。',
 '张艺谋', '沈腾, 易烊千玺, 张译', 159, '悬疑/喜剧', '2023-01-22', 8.0, 'OFF'),
('长安三万里', 'https://picsum.photos/seed/changan/300/420',
 '以高适与李白的交往为主线，展现盛唐诗人群像的动画长卷。',
 '谢君伟, 邹靖', '杨天翔, 凌振赫', 168, '动画/历史', '2023-07-08', 8.2, 'SHOWING'),
('哪吒之魔童闹海', 'https://picsum.photos/seed/nezha2/300/420',
 '哪吒与敖丙魂魄将散，太乙真人以七色宝莲重塑肉身，新劫难接踵而至。',
 '饺子', '吕艳婷, 囧森瑟夫', 144, '动画/奇幻', '2025-01-29', 9.1, 'UPCOMING'),
('盗梦空间', 'https://picsum.photos/seed/inception/300/420',
 '造梦师潜入他人梦境窃取秘密，并试图在意识深处植入一个念头。',
 '克里斯托弗·诺兰', '莱昂纳多·迪卡普里奥, 约瑟夫·高登-莱维特', 148, '科幻/悬疑', '2010-09-01', 9.4, 'SHOWING'),
('疯狂动物城', 'https://picsum.photos/seed/zootopia/300/420',
 '兔子警官朱迪与狐狸尼克联手，揭开动物城背后的惊天阴谋。',
 '拜伦·霍华德, 瑞奇·摩尔', '金妮弗·古德温, 杰森·贝特曼', 109, '动画/喜剧', '2016-03-04', 9.2, 'SHOWING'),
('海上钢琴师', 'https://picsum.photos/seed/pianist/300/420',
 '天才钢琴师 1900 一生未曾踏上陆地，与弗吉尼亚号共存亡。',
 '朱塞佩·托纳多雷', '蒂姆·罗斯, 普路特·泰勒·文斯', 165, '剧情/音乐', '2019-11-15', 9.3, 'SHOWING'),
('霸王别姬', 'https://picsum.photos/seed/farewell/300/420',
 '程蝶衣与段小楼半个世纪的爱恨纠葛，梨园行当的时代悲歌。',
 '陈凯歌', '张国荣, 张丰毅, 巩俐', 171, '剧情/历史', '1993-01-01', 9.6, 'SHOWING'),
('让子弹飞', 'https://picsum.photos/seed/bullets/300/420',
 '张麻子赴鹅城上任县长，与恶霸黄四郎斗智斗勇。',
 '姜文', '姜文, 葛优, 周润发', 132, '剧情/喜剧', '2010-12-16', 9.0, 'SHOWING'),
('千与千寻', 'https://picsum.photos/seed/spirited/300/420',
 '少女千寻误入神隐世界，为救父母而踏上奇幻冒险。',
 '宫崎骏', '柊瑠美, 入野自由', 125, '动画/奇幻', '2019-06-21', 9.4, 'SHOWING');

-- 2 个影厅
INSERT INTO hall (name, `rows`, `cols`) VALUES
('1号厅', 8, 10),
('2号厅', 6, 8);

-- ---------------------------------------------------------------------
-- 排期：未来 7 天 × (1号厅 4 场 + 2号厅 3 场) = 49 场。
-- 每天排两部影片 A/B（A/B 按日循环取 11 部），同一影片一天在同厅可多场次，
-- 使日期/影厅筛选有余票对照空间。
-- ---------------------------------------------------------------------
INSERT INTO schedule (movie_id, hall_id, show_date, start_time, price)
SELECT
  CASE sess.movie_slot WHEN 'A' THEN days.mA ELSE days.mB END AS movie_id,
  sess.hall_id,
  days.show_date,
  sess.start_time,
  CASE sess.hall_id WHEN 1 THEN 39.90 ELSE 45.00 END AS price
FROM
  (SELECT d.show_date,
          MOD(2 * (d.n - 1), 11) + 1 AS mA,
          MOD(2 * (d.n - 1) + 1, 11) + 1 AS mB
   FROM (SELECT DATE_ADD(CURDATE(), INTERVAL (n - 1) DAY) AS show_date, n
         FROM (SELECT 1 AS n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL
               SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7) days) d) days
CROSS JOIN
  (SELECT 1 AS hall_id, '09:30' AS start_time, 'A' AS movie_slot UNION ALL
   SELECT 1, '13:00', 'B' UNION ALL
   SELECT 1, '16:30', 'A' UNION ALL
   SELECT 1, '20:00', 'B' UNION ALL
   SELECT 2, '10:30', 'A' UNION ALL
   SELECT 2, '14:30', 'B' UNION ALL
   SELECT 2, '19:00', 'A') sess;

-- ---------------------------------------------------------------------
-- 座位状态：为每个排期按影厅布局生成全部 schedule_seat 行（默认 AVAILABLE）
-- ---------------------------------------------------------------------
INSERT INTO schedule_seat (schedule_id, row_no, col_no)
SELECT s.id, r.n AS row_no, c.n AS col_no
FROM schedule s
JOIN hall h ON h.id = s.hall_id
CROSS JOIN (SELECT 1 AS n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL
            SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8) r
CROSS JOIN (SELECT 1 AS n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL
            SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL
            SELECT 9 UNION ALL SELECT 10) c
WHERE r.n <= h.`rows` AND c.n <= h.`cols`;
