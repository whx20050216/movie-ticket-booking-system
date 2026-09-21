-- =====================================================================
-- 电影院订票系统 建库脚本（DOC-004 §5 cinema.sql）
-- 库名 cinema，字符集 utf8mb4，引擎 InnoDB
-- 初始数据：管理员 admin / <redacted>（BCrypt）、5 部电影、2 个影厅、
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

-- 5 部电影（4 部在映 + 1 部即将上映）
INSERT INTO movie (title, poster, synopsis, director, actors, duration, genre, release_date, rating, status) VALUES
('星际穿越', 'https://picsum.photos/seed/interstellar/300/420',
 '一队探险家穿越虫洞，为人类寻找新家园的史诗旅程。',
 '克里斯托弗·诺兰', '马修·麦康纳, 安妮·海瑟薇, 杰西卡·查斯坦', 169, '科幻/冒险', '2014-11-12', 9.3, 'SHOWING'),
('流浪地球2', 'https://picsum.photos/seed/wandering2/300/420',
 '太阳危机迫在眉睫，人类启动"移山计划"，试图带着地球逃离太阳系。',
 '郭帆', '吴京, 刘德华, 李雪健', 173, '科幻/灾难', '2023-01-22', 8.3, 'SHOWING'),
('满江红', 'https://picsum.photos/seed/manjianghong/300/420',
 '南宋绍兴年间，一场扑朔迷离的迷局在相府深处展开。',
 '张艺谋', '沈腾, 易烊千玺, 张译', 159, '悬疑/喜剧', '2023-01-22', 8.0, 'SHOWING'),
('长安三万里', 'https://picsum.photos/seed/changan/300/420',
 '以高适与李白的交往为主线，展现盛唐诗人群像的动画长卷。',
 '谢君伟, 邹靖', '杨天翔, 凌振赫', 168, '动画/历史', '2023-07-08', 8.2, 'SHOWING'),
('哪吒之魔童闹海', 'https://picsum.photos/seed/nezha2/300/420',
 '哪吒与敖丙魂魄将散，太乙真人以七色宝莲重塑肉身，新劫难接踵而至。',
 '饺子', '吕艳婷, 囧森瑟夫', 144, '动画/奇幻', '2025-01-29', 9.1, 'UPCOMING');

-- 2 个影厅
INSERT INTO hall (name, `rows`, `cols`) VALUES
('1号厅', 8, 10),
('2号厅', 6, 8);

-- ---------------------------------------------------------------------
-- 排期：未来 7 天 × (1号厅 4 场 + 2号厅 3 场) = 49 场；电影按场次顺序循环取 5 部
-- ---------------------------------------------------------------------
INSERT INTO schedule (movie_id, hall_id, show_date, start_time, price)
SELECT
  ((seq.rn - 1) MOD 5) + 1 AS movie_id,
  seq.hall_id,
  seq.show_date,
  seq.start_time,
  CASE seq.hall_id WHEN 1 THEN 39.90 ELSE 45.00 END AS price
FROM (
  SELECT
    ROW_NUMBER() OVER (ORDER BY d.show_date, c.hall_id, c.start_time) AS rn,
    c.hall_id,
    d.show_date,
    c.start_time
  FROM
    (SELECT DATE_ADD(CURDATE(), INTERVAL n DAY) AS show_date
     FROM (SELECT 1 AS n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL
           SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7) days) d
  CROSS JOIN
    (SELECT 1 AS hall_id, '09:30' AS start_time UNION ALL
     SELECT 1, '13:00' UNION ALL
     SELECT 1, '16:30' UNION ALL
     SELECT 1, '20:00' UNION ALL
     SELECT 2, '10:30' UNION ALL
     SELECT 2, '14:30' UNION ALL
     SELECT 2, '19:00') c
) seq;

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
