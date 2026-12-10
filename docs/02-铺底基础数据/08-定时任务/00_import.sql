-- 08-定时任务   铺底导入（单表，无外键）
-- 用法：本目录下执行  mysql --default-character-set=utf8mb4 库名 < 00_import.sql
SET NAMES utf8mb4;

SOURCE ./ssl_scheduled_job.sql;