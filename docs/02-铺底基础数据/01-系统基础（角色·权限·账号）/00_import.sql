-- 01-系统基础（角色·权限·账号）   铺底导入（同域内表间无外键，顺序仅为阅读方便）
-- 用法：本目录下执行  mysql --default-character-set=utf8mb4 库名 < 00_import.sql
SET NAMES utf8mb4;

SOURCE ./ssl_sys_role.sql;
SOURCE ./ssl_role_perm.sql;
SOURCE ./ssl_sys_user.sql;
