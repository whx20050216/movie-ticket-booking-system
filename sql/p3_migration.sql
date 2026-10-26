-- P2 数据库升级到 P3：执行前备份，仅运行一次，不删除业务数据。
USE cinema;

ALTER TABLE `order`
  DROP KEY idx_status_expire,
  ADD KEY idx_status_expire_id (status, expire_time, id);
