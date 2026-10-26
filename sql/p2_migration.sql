-- P1 数据库升级到 P2：执行前备份，仅运行一次，不删除业务数据。
USE cinema;

DELIMITER $$
CREATE PROCEDURE p2_precheck()
BEGIN
  IF EXISTS (SELECT 1 FROM schedule s LEFT JOIN movie m ON m.id=s.movie_id WHERE m.id IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='schedule 存在无效 movie_id';
  END IF;
  IF EXISTS (SELECT 1 FROM schedule s LEFT JOIN hall h ON h.id=s.hall_id WHERE h.id IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='schedule 存在无效 hall_id';
  END IF;
  IF EXISTS (SELECT 1 FROM schedule_seat ss LEFT JOIN schedule s ON s.id=ss.schedule_id WHERE s.id IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='schedule_seat 存在无效 schedule_id';
  END IF;
  IF EXISTS (SELECT 1 FROM `order` o LEFT JOIN user u ON u.id=o.user_id WHERE u.id IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='order 存在无效 user_id';
  END IF;
  IF EXISTS (SELECT 1 FROM `order` o LEFT JOIN schedule s ON s.id=o.schedule_id WHERE s.id IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='order 存在无效 schedule_id';
  END IF;
  IF EXISTS (SELECT 1 FROM order_item oi LEFT JOIN `order` o ON o.id=oi.order_id WHERE o.id IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='order_item 存在无效 order_id';
  END IF;
  IF EXISTS (SELECT 1 FROM order_item GROUP BY order_id,row_no,col_no HAVING COUNT(*)>1) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='order_item 存在重复座位坐标';
  END IF;
END$$
CALL p2_precheck()$$
DROP PROCEDURE p2_precheck$$
DELIMITER ;

ALTER TABLE user
  ADD COLUMN token_version BIGINT NOT NULL DEFAULT 0 AFTER status,
  ADD CONSTRAINT chk_user_role CHECK (role IN ('USER', 'ADMIN')),
  ADD CONSTRAINT chk_user_status CHECK (status IN (0, 1)),
  ADD CONSTRAINT chk_user_token_version CHECK (token_version >= 0);

ALTER TABLE movie
  ADD CONSTRAINT chk_movie_duration CHECK (duration > 0),
  ADD CONSTRAINT chk_movie_rating CHECK (rating IS NULL OR rating BETWEEN 0 AND 10),
  ADD CONSTRAINT chk_movie_status CHECK (status IN ('UPCOMING', 'SHOWING', 'OFF'));

ALTER TABLE hall
  ADD CONSTRAINT chk_hall_rows CHECK (`rows` > 0),
  ADD CONSTRAINT chk_hall_cols CHECK (`cols` > 0);

ALTER TABLE schedule
  ADD CONSTRAINT chk_schedule_price CHECK (price > 0),
  ADD CONSTRAINT chk_schedule_status CHECK (status IN (0, 1)),
  ADD CONSTRAINT fk_schedule_movie FOREIGN KEY (movie_id) REFERENCES movie (id) ON DELETE RESTRICT,
  ADD CONSTRAINT fk_schedule_hall FOREIGN KEY (hall_id) REFERENCES hall (id) ON DELETE RESTRICT;

ALTER TABLE schedule_seat
  ADD CONSTRAINT chk_schedule_seat_coords CHECK (row_no > 0 AND col_no > 0),
  ADD CONSTRAINT chk_schedule_seat_status CHECK (status IN ('AVAILABLE', 'LOCKED', 'SOLD')),
  ADD CONSTRAINT fk_schedule_seat_schedule FOREIGN KEY (schedule_id) REFERENCES schedule (id) ON DELETE CASCADE;

ALTER TABLE `order`
  ADD KEY idx_order_schedule_status (schedule_id, status),
  ADD CONSTRAINT chk_order_total_price CHECK (total_price >= 0),
  ADD CONSTRAINT chk_order_status CHECK (status IN ('PENDING', 'PAID', 'CANCELLED', 'REFUNDED')),
  ADD CONSTRAINT fk_order_user FOREIGN KEY (user_id) REFERENCES user (id) ON DELETE RESTRICT,
  ADD CONSTRAINT fk_order_schedule FOREIGN KEY (schedule_id) REFERENCES schedule (id) ON DELETE RESTRICT;

ALTER TABLE order_item
  DROP KEY idx_order,
  ADD UNIQUE KEY uk_order_item_coord (order_id, row_no, col_no),
  ADD CONSTRAINT chk_order_item_coords CHECK (row_no > 0 AND col_no > 0),
  ADD CONSTRAINT chk_order_item_price CHECK (price >= 0),
  ADD CONSTRAINT fk_order_item_order FOREIGN KEY (order_id) REFERENCES `order` (id) ON DELETE CASCADE;
