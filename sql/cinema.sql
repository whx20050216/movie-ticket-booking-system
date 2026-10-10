-- =====================================================================
-- 电影院订票系统 建库脚本（DOC-004 §5 cinema.sql）
-- 库名 cinema，字符集 utf8mb4，引擎 InnoDB
-- 初始数据：管理员 admin / <redacted>（BCrypt）、11 部电影、2 个影厅、
--           未来 7 天每天每厅 3~4 个场次（共 49 场）及全部 schedule_seat 行
-- 重复执行安全：脚本开头整库重建（会清空已有数据）
-- =====================================================================

DROP DATABASE IF EXISTS cinema;
CREATE DATABASE IF NOT EXISTS cinema DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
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
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP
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
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. 影厅表
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS hall (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(32) NOT NULL UNIQUE,
  `rows` INT NOT NULL,
  `cols` INT NOT NULL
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
  KEY idx_hall_date (hall_id, show_date, start_time),
  KEY idx_movie_date (movie_id, show_date)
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
  UNIQUE KEY uk_sched_seat (schedule_id, row_no, col_no)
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
  KEY idx_status_expire (status, expire_time)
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
  KEY idx_order (order_id)
) ENGINE=InnoDB;

-- =====================================================================
-- 初始数据
-- =====================================================================

-- 管理员（密码 <redacted> 的 BCrypt 密文）与一名测试用户（test / <redacted>）
INSERT INTO user (username, password, nickname, phone, email, role, status) VALUES
('admin', '<redacted-bcrypt-hash>', '管理员', '13800000001', 'admin@cinema.local', 'ADMIN', 1),
('test',  '<redacted-bcrypt-hash>', '测试用户', '13800000002', 'test@cinema.local', 'USER', 1);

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

-- ---------------------------------------------------------------------
-- 演示数据扩充（可重复执行：INSERT IGNORE + 存在性守卫，重复执行无副作用）
-- <redacted>；已出票订单与座位一一对应，退票/取消订单不占座
-- ---------------------------------------------------------------------

INSERT IGNORE INTO user (username, password, nickname, role, status) VALUES
('user1', '<redacted-bcrypt-hash>', '演示用户1', 'USER', 1),
('user2', '<redacted-bcrypt-hash>', '演示用户2', 'USER', 1),
('user3', '<redacted-bcrypt-hash>', '演示用户3', 'USER', 1),
('user4', '<redacted-bcrypt-hash>', '演示用户4', 'USER', 1),
('user5', '<redacted-bcrypt-hash>', '演示用户5', 'USER', 1);

-- DEMO-P-01-A 星际穿越 已出票 2张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-01-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 6 DAY) AND s.start_time = '09:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '星际穿越'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-01-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-01-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-01-B 星际穿越 已出票 3张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-01-B', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '星际穿越'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-01-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-01-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-01-C 星际穿越 已出票 1张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-01-C', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '星际穿越'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-01-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-01-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-02-A 流浪地球2 已出票 4张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-02-A', u.id, s.id, s.price * 4, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 6 DAY) AND s.start_time = '13:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 4
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-02-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 4;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-02-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-02-B 流浪地球2 已出票 2张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-02-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '16:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-02-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-02-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-02-C 流浪地球2 已出票 3张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-02-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-02-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-02-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-04-A 长安三万里 已出票 1张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-04-A', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 5 DAY) AND s.start_time = '13:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '长安三万里'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-04-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-04-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-04-B 长安三万里 已出票 2张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-04-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 5 DAY) AND s.start_time = '14:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '长安三万里'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-04-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-04-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-04-C 长安三万里 已出票 4张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-04-C', u.id, s.id, s.price * 4, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 5 DAY) AND s.start_time = '20:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '长安三万里'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 4
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-04-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 4;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-04-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-06-A 盗梦空间 已出票 2张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-06-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 4 DAY) AND s.start_time = '13:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '盗梦空间'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-06-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-06-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-06-B 盗梦空间 已出票 3张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-06-B', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 4 DAY) AND s.start_time = '14:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '盗梦空间'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-06-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-06-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-06-C 盗梦空间 已出票 1张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-06-C', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 4 DAY) AND s.start_time = '20:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '盗梦空间'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-06-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-06-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-07-A 疯狂动物城 已出票 3张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-07-A', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '09:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '疯狂动物城'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-07-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-07-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-07-B 疯狂动物城 已出票 1张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-07-B', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '10:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '疯狂动物城'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-07-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-07-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-07-C 疯狂动物城 已出票 2张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-07-C', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '16:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '疯狂动物城'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-07-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-07-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-08-A 海上钢琴师 已出票 4张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-08-A', u.id, s.id, s.price * 4, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '13:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '海上钢琴师'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 4
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-08-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 4;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-08-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-08-B 海上钢琴师 已出票 2张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-08-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '14:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '海上钢琴师'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-08-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-08-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-08-C 海上钢琴师 已出票 3张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-08-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '20:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '海上钢琴师'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-08-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-08-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-09-A 霸王别姬 已出票 1张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-09-A', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '09:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-09-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-09-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-09-B 霸王别姬 已出票 2张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-09-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '10:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-09-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-09-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-09-C 霸王别姬 已出票 4张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-09-C', u.id, s.id, s.price * 4, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '16:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 4
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-09-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 4;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-09-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-10-A 让子弹飞 已出票 3张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-10-A', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '13:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '让子弹飞'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-10-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-10-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-10-B 让子弹飞 已出票 1张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-10-B', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '14:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '让子弹飞'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-10-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-10-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-10-C 让子弹飞 已出票 2张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-10-C', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '20:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '让子弹飞'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-10-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-10-C' AND ss.status = 'AVAILABLE';

-- DEMO-P-11-A 千与千寻 已出票 2张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-11-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '09:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '千与千寻'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-11-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-11-A' AND ss.status = 'AVAILABLE';

-- DEMO-P-11-B 千与千寻 已出票 4张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-11-B', u.id, s.id, s.price * 4, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '10:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '千与千寻'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 4
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-11-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 4;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-11-B' AND ss.status = 'AVAILABLE';

-- DEMO-P-11-C 千与千寻 已出票 1张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-P-11-C', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '千与千寻'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 1
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-P-11-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-P-11-C' AND ss.status = 'AVAILABLE';

-- DEMO-R-01-A 星际穿越 已退票 2张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-R-01-A', u.id, s.id, s.price * 2, 'REFUNDED',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 6 DAY) AND s.start_time = '10:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '星际穿越'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-R-01-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;

-- DEMO-R-02-A 流浪地球2 已退票 2张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-R-02-A', u.id, s.id, s.price * 2, 'REFUNDED',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 6 DAY) AND s.start_time = '14:30:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-R-02-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;

-- DEMO-R-11-A 千与千寻 已退票 3张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-R-11-A', u.id, s.id, s.price * 3, 'REFUNDED',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '千与千寻'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-R-11-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;

-- DEMO-C-07-A 疯狂动物城 已取消 2张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-C-07-A', u.id, s.id, s.price * 2, 'CANCELLED',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 3 DAY) AND s.start_time = '19:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '疯狂动物城'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-C-07-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;

-- DEMO-C-09-A 霸王别姬 已取消 1张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-C-09-A', u.id, s.id, s.price * 1, 'CANCELLED',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_SUB(CURDATE(), INTERVAL 2 DAY) AND s.start_time = '19:00:00'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-C-09-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 1;

-- DEMO-X-01-星际穿越 星际穿越 已出票 2张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-星际穿越', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '星际穿越'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-星际穿越'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-星际穿越' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-流浪地球2 流浪地球2 已出票 2张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-流浪地球2', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-流浪地球2'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-流浪地球2' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-长安三万里 长安三万里 已出票 2张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-长安三万里', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '长安三万里'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-长安三万里'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-长安三万里' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-盗梦空间 盗梦空间 已出票 2张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-盗梦空间', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '盗梦空间'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-盗梦空间'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-盗梦空间' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-疯狂动物城 疯狂动物城 已出票 2张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-疯狂动物城', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '疯狂动物城'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-疯狂动物城'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-疯狂动物城' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-海上钢琴师 海上钢琴师 已出票 2张 user1
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-海上钢琴师', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '海上钢琴师'
WHERE u.username = 'user1'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-海上钢琴师'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-海上钢琴师' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-霸王别姬 霸王别姬 已出票 2张 user2
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-霸王别姬', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user2'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-霸王别姬'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-霸王别姬' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-让子弹飞 让子弹飞 已出票 2张 user3
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-让子弹飞', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '让子弹飞'
WHERE u.username = 'user3'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-让子弹飞'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-让子弹飞' AND ss.status = 'AVAILABLE';

-- DEMO-X-01-千与千寻 千与千寻 已出票 2张 user4
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-01-千与千寻', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '千与千寻'
WHERE u.username = 'user4'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 2 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-01-千与千寻'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 2;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-01-千与千寻' AND ss.status = 'AVAILABLE';

-- DEMO-X-02-星际穿越 星际穿越 已出票 3张 user5
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO-X-02-星际穿越', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date BETWEEN DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND DATE_ADD(CURDATE(), INTERVAL 6 DAY)
JOIN movie m ON m.id = s.movie_id AND m.title = '星际穿越'
WHERE u.username = 'user5'
  AND (SELECT COUNT(*) FROM schedule_seat ss WHERE ss.schedule_id = s.id AND ss.status = 'AVAILABLE') >= 3 ORDER BY s.show_date, s.start_time
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT ss.schedule_id, ss.row_no, ss.col_no FROM schedule_seat ss WHERE ss.status = 'AVAILABLE') t
  ON t.schedule_id = o.schedule_id
WHERE o.order_no = 'DEMO-X-02-星际穿越'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id)
LIMIT 3;
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO-X-02-星际穿越' AND ss.status = 'AVAILABLE';
-- ---------------------------------------------------------------------
-- 演示数据重撒 2026-10-08：10/8、10/9 场次已售座位随机化（小簇+散点）
-- 幂等：order_no 唯一 + INSERT IGNORE；座位 AVAILABLE 条件更新；重复执行无副作用
-- ---------------------------------------------------------------------

-- 1. 清理旧版规则分布造单（DEMO2-*），同步释放其 SOLD 座位
UPDATE schedule_seat ss JOIN `order` o ON o.schedule_id = ss.schedule_id AND o.order_no LIKE 'DEMO2-%'
SET ss.status = 'AVAILABLE', ss.lock_expire_time = NULL WHERE ss.status = 'SOLD';
DELETE oi FROM order_item oi JOIN `order` o ON o.id = oi.order_id WHERE o.order_no LIKE 'DEMO2-%';
DELETE FROM `order` WHERE order_no LIKE 'DEMO2-%';

-- 2. 重新撒点：每场 8~20 座，70% 为 2~3 座相邻小簇（单人/情侣/三口之家），30% 单座散点
-- DEMO3-S1-A 流浪地球2 19:30:00 2张 user1 座位[(8, 4), (8, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 8 row_no, 4 col_no UNION ALL SELECT 8 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S1-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S1-B 流浪地球2 19:30:00 3张 user2 座位[(5, 2), (5, 3), (5, 4)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-B', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 2 col_no UNION ALL SELECT 5 row_no, 3 col_no UNION ALL SELECT 5 row_no, 4 col_no) t
WHERE o.order_no = 'DEMO3-S1-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S1-C 流浪地球2 19:30:00 3张 user1 座位[(7, 2), (7, 3), (7, 4)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 7 row_no, 2 col_no UNION ALL SELECT 7 row_no, 3 col_no UNION ALL SELECT 7 row_no, 4 col_no) t
WHERE o.order_no = 'DEMO3-S1-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S1-D 流浪地球2 19:30:00 1张 user5 座位[(8, 1)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-D', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 8 row_no, 1 col_no) t
WHERE o.order_no = 'DEMO3-S1-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S1-E 流浪地球2 19:30:00 1张 user3 座位[(7, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-E', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 7 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S1-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S1-F 流浪地球2 19:30:00 1张 user4 座位[(4, 4)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-F', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 4 col_no) t
WHERE o.order_no = 'DEMO3-S1-F'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-F' AND ss.status = 'AVAILABLE';

-- DEMO3-S1-G 流浪地球2 19:30:00 1张 user4 座位[(5, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S1-G', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '19:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S1-G'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S1-G' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-A 霸王别姬 21:00:00 2张 user1 座位[(1, 1), (1, 2)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 1 row_no, 1 col_no UNION ALL SELECT 1 row_no, 2 col_no) t
WHERE o.order_no = 'DEMO3-S2-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-B 霸王别姬 21:00:00 3张 user1 座位[(1, 4), (1, 5), (1, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-B', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 1 row_no, 4 col_no UNION ALL SELECT 1 row_no, 5 col_no UNION ALL SELECT 1 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S2-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-C 霸王别姬 21:00:00 2张 user5 座位[(3, 7), (3, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-C', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 7 col_no UNION ALL SELECT 3 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S2-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-D 霸王别姬 21:00:00 2张 user1 座位[(3, 2), (3, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-D', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 2 col_no UNION ALL SELECT 3 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S2-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-E 霸王别姬 21:00:00 3张 user4 座位[(6, 1), (6, 2), (6, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-E', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 1 col_no UNION ALL SELECT 6 row_no, 2 col_no UNION ALL SELECT 6 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S2-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-F 霸王别姬 21:00:00 1张 user1 座位[(6, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-F', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S2-F'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-F' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-G 霸王别姬 21:00:00 1张 user1 座位[(2, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-G', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 2 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S2-G'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-G' AND ss.status = 'AVAILABLE';

-- DEMO3-S2-H 霸王别姬 21:00:00 1张 user4 座位[(5, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S2-H', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = CURDATE() AND s.start_time = '21:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S2-H'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S2-H' AND ss.status = 'AVAILABLE';

-- DEMO3-S3-A 流浪地球2 13:00:00 3张 user3 座位[(6, 7), (6, 8), (6, 9)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S3-A', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '13:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 7 col_no UNION ALL SELECT 6 row_no, 8 col_no UNION ALL SELECT 6 row_no, 9 col_no) t
WHERE o.order_no = 'DEMO3-S3-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S3-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S3-B 流浪地球2 13:00:00 2张 user3 座位[(5, 5), (5, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S3-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '13:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 5 col_no UNION ALL SELECT 5 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S3-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S3-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S3-C 流浪地球2 13:00:00 3张 user2 座位[(2, 6), (2, 7), (2, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S3-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '13:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 2 row_no, 6 col_no UNION ALL SELECT 2 row_no, 7 col_no UNION ALL SELECT 2 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S3-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S3-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S3-D 流浪地球2 13:00:00 1张 user1 座位[(1, 4)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S3-D', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '13:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 1 row_no, 4 col_no) t
WHERE o.order_no = 'DEMO3-S3-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S3-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S3-E 流浪地球2 13:00:00 1张 user2 座位[(4, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S3-E', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '13:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S3-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S3-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-A 流浪地球2 14:30:00 2张 user3 座位[(3, 1), (3, 2)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 1 col_no UNION ALL SELECT 3 row_no, 2 col_no) t
WHERE o.order_no = 'DEMO3-S4-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-B 流浪地球2 14:30:00 2张 user2 座位[(3, 6), (3, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 6 col_no UNION ALL SELECT 3 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S4-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-C 流浪地球2 14:30:00 3张 user2 座位[(5, 3), (5, 4), (5, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 3 col_no UNION ALL SELECT 5 row_no, 4 col_no UNION ALL SELECT 5 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S4-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-D 流浪地球2 14:30:00 2张 user4 座位[(1, 6), (1, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-D', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 1 row_no, 6 col_no UNION ALL SELECT 1 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S4-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-E 流浪地球2 14:30:00 3张 user4 座位[(1, 1), (1, 2), (1, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-E', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 1 row_no, 1 col_no UNION ALL SELECT 1 row_no, 2 col_no UNION ALL SELECT 1 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S4-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-F 流浪地球2 14:30:00 3张 user2 座位[(4, 1), (4, 2), (4, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-F', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 1 col_no UNION ALL SELECT 4 row_no, 2 col_no UNION ALL SELECT 4 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S4-F'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-F' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-G 流浪地球2 14:30:00 1张 user2 座位[(4, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-G', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S4-G'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-G' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-H 流浪地球2 14:30:00 1张 user3 座位[(2, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-H', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 2 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S4-H'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-H' AND ss.status = 'AVAILABLE';

-- DEMO3-S4-I 流浪地球2 14:30:00 1张 user5 座位[(6, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S4-I', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '14:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S4-I'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S4-I' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-A 流浪地球2 20:00:00 2张 user4 座位[(3, 4), (3, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 4 col_no UNION ALL SELECT 3 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S5-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-B 流浪地球2 20:00:00 3张 user4 座位[(8, 6), (8, 7), (8, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-B', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 8 row_no, 6 col_no UNION ALL SELECT 8 row_no, 7 col_no UNION ALL SELECT 8 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S5-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-C 流浪地球2 20:00:00 3张 user1 座位[(5, 3), (5, 4), (5, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 3 col_no UNION ALL SELECT 5 row_no, 4 col_no UNION ALL SELECT 5 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S5-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-D 流浪地球2 20:00:00 2张 user5 座位[(3, 1), (3, 2)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-D', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 1 col_no UNION ALL SELECT 3 row_no, 2 col_no) t
WHERE o.order_no = 'DEMO3-S5-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-E 流浪地球2 20:00:00 2张 user4 座位[(8, 1), (8, 2)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-E', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 8 row_no, 1 col_no UNION ALL SELECT 8 row_no, 2 col_no) t
WHERE o.order_no = 'DEMO3-S5-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-F 流浪地球2 20:00:00 3张 user5 座位[(2, 4), (2, 5), (2, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-F', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 2 row_no, 4 col_no UNION ALL SELECT 2 row_no, 5 col_no UNION ALL SELECT 2 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S5-F'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-F' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-G 流浪地球2 20:00:00 1张 user4 座位[(4, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-G', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S5-G'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-G' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-H 流浪地球2 20:00:00 1张 user5 座位[(4, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-H', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S5-H'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-H' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-I 流浪地球2 20:00:00 1张 user2 座位[(6, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-I', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S5-I'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-I' AND ss.status = 'AVAILABLE';

-- DEMO3-S5-J 流浪地球2 20:00:00 1张 user4 座位[(5, 1)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S5-J', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '20:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '流浪地球2'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 1 col_no) t
WHERE o.order_no = 'DEMO3-S5-J'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S5-J' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-A 霸王别姬 16:30:00 2张 user5 座位[(4, 6), (4, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-A', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 6 col_no UNION ALL SELECT 4 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S6-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-B 霸王别姬 16:30:00 3张 user4 座位[(3, 4), (3, 5), (3, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-B', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 4 col_no UNION ALL SELECT 3 row_no, 5 col_no UNION ALL SELECT 3 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S6-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-C 霸王别姬 16:30:00 3张 user3 座位[(6, 5), (6, 6), (6, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 5 col_no UNION ALL SELECT 6 row_no, 6 col_no UNION ALL SELECT 6 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S6-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-D 霸王别姬 16:30:00 3张 user1 座位[(2, 5), (2, 6), (2, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-D', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 2 row_no, 5 col_no UNION ALL SELECT 2 row_no, 6 col_no UNION ALL SELECT 2 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S6-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-E 霸王别姬 16:30:00 2张 user3 座位[(5, 4), (5, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-E', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 4 col_no UNION ALL SELECT 5 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S6-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-F 霸王别姬 16:30:00 2张 user3 座位[(3, 8), (3, 9)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-F', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 8 col_no UNION ALL SELECT 3 row_no, 9 col_no) t
WHERE o.order_no = 'DEMO3-S6-F'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-F' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-G 霸王别姬 16:30:00 1张 user4 座位[(8, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-G', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 8 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S6-G'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-G' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-H 霸王别姬 16:30:00 1张 user3 座位[(7, 3)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-H', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user3'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 7 row_no, 3 col_no) t
WHERE o.order_no = 'DEMO3-S6-H'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-H' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-I 霸王别姬 16:30:00 1张 user5 座位[(5, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-I', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S6-I'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-I' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-J 霸王别姬 16:30:00 1张 user5 座位[(1, 2)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-J', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 1 row_no, 2 col_no) t
WHERE o.order_no = 'DEMO3-S6-J'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-J' AND ss.status = 'AVAILABLE';

-- DEMO3-S6-K 霸王别姬 16:30:00 1张 user5 座位[(7, 8)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S6-K', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '16:30:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '1号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user5'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 7 row_no, 8 col_no) t
WHERE o.order_no = 'DEMO3-S6-K'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S6-K' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-A 霸王别姬 19:00:00 3张 user2 座位[(3, 4), (3, 5), (3, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-A', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 4 col_no UNION ALL SELECT 3 row_no, 5 col_no UNION ALL SELECT 3 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S7-A'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-A' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-B 霸王别姬 19:00:00 2张 user2 座位[(4, 1), (4, 2)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-B', u.id, s.id, s.price * 2, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 1 col_no UNION ALL SELECT 4 row_no, 2 col_no) t
WHERE o.order_no = 'DEMO3-S7-B'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-B' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-C 霸王别姬 19:00:00 3张 user4 座位[(4, 4), (4, 5), (4, 6)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-C', u.id, s.id, s.price * 3, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 4 row_no, 4 col_no UNION ALL SELECT 4 row_no, 5 col_no UNION ALL SELECT 4 row_no, 6 col_no) t
WHERE o.order_no = 'DEMO3-S7-C'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-C' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-D 霸王别姬 19:00:00 1张 user2 座位[(3, 7)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-D', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 3 row_no, 7 col_no) t
WHERE o.order_no = 'DEMO3-S7-D'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-D' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-E 霸王别姬 19:00:00 1张 user1 座位[(5, 1)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-E', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user1'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 5 row_no, 1 col_no) t
WHERE o.order_no = 'DEMO3-S7-E'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-E' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-F 霸王别姬 19:00:00 1张 user4 座位[(2, 5)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-F', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user4'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 2 row_no, 5 col_no) t
WHERE o.order_no = 'DEMO3-S7-F'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-F' AND ss.status = 'AVAILABLE';

-- DEMO3-S7-G 霸王别姬 19:00:00 1张 user2 座位[(6, 1)]
INSERT IGNORE INTO `order` (order_no, user_id, schedule_id, total_price, status, expire_time, create_time, update_time)
SELECT 'DEMO3-S7-G', u.id, s.id, s.price * 1, 'PAID',
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR + INTERVAL 15 MINUTE,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 5 HOUR,
       TIMESTAMP(s.show_date, s.start_time) - INTERVAL 4 HOUR
FROM user u
JOIN schedule s ON s.status = 1 AND s.show_date = DATE_ADD(CURDATE(), INTERVAL 1 DAY) AND s.start_time = '19:00:00'
JOIN hall h ON h.id = s.hall_id AND h.name = '2号厅'
JOIN movie m ON m.id = s.movie_id AND m.title = '霸王别姬'
WHERE u.username = 'user2'
LIMIT 1;
INSERT INTO order_item (order_id, row_no, col_no, price)
SELECT o.id, t.row_no, t.col_no, s.price
FROM `order` o
JOIN schedule s ON s.id = o.schedule_id
JOIN (SELECT 6 row_no, 1 col_no) t
WHERE o.order_no = 'DEMO3-S7-G'
  AND NOT EXISTS (SELECT 1 FROM order_item x WHERE x.order_id = o.id);
UPDATE schedule_seat ss
JOIN order_item oi ON oi.row_no = ss.row_no AND oi.col_no = ss.col_no
JOIN `order` o ON o.id = oi.order_id AND o.schedule_id = ss.schedule_id
SET ss.status = 'SOLD', ss.lock_expire_time = NULL
WHERE o.order_no = 'DEMO3-S7-G' AND ss.status = 'AVAILABLE';
