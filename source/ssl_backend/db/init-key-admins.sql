-- ============================================================
-- csssl 平台级系统账号（admin + keyman1~5）
-- 由 docs/02-铺底基础数据/01-系统基础（角色·权限·账号）/ssl_sys_user.sql 合并生成于 2026-12-10 —— 本文件是产物，勿直接改；改结构请改源文件后重跑
-- source/ssl_backend/db/build-from-docs.sh
-- ============================================================
-- 新建公司的保管人下拉只认 KEY_ADMIN 角色，而这 5 个账号是平台级（company_uscc 为空）。
-- 没有它们，「新建公司」的保管人下拉是空的、根本建不了公司。
-- 口令统一 123456（BCrypt），上线前必须改。

-- 表：ssl_sys_user
-- 内容：平台级系统账号（admin + keyman1~5，建公司的保管人下拉依赖这 5 个 KEY_ADMIN）
-- 行数：6    幂等：先清空本表再插入，可重复执行

DELETE FROM `ssl_sys_user` WHERE username IN ('admin','keyman1','keyman2','keyman3','keyman4','keyman5');

INSERT INTO `ssl_sys_user` (`id`, `username`, `password`, `real_name`, `role_code`, `status`, `last_login_time`, `last_login_ip`, `failed_attempts`, `locked_until`, `token_version`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`) VALUES (1, 'keyman1', '$2a$10$UnxLvi4PXVz9kXu/onfjremQOjyZg7a394BIZxkTRLAlDt5JObSPe', '密钥保管人甲', 'KEY_ADMIN', 1, '2026-11-05 16:51:02', '0:0:0:0:0:0:0:1', 0, NULL, 0, NULL, '系统', '2026-11-03 13:55:10', NULL, NULL, '2026-11-05 16:51:03');
INSERT INTO `ssl_sys_user` (`id`, `username`, `password`, `real_name`, `role_code`, `status`, `last_login_time`, `last_login_ip`, `failed_attempts`, `locked_until`, `token_version`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`) VALUES (2, 'keyman2', '$2a$10$UnxLvi4PXVz9kXu/onfjremQOjyZg7a394BIZxkTRLAlDt5JObSPe', '密钥保管人乙', 'KEY_ADMIN', 1, '2026-11-03 20:02:15', '0:0:0:0:0:0:0:1', 0, NULL, 0, NULL, '系统', '2026-11-03 13:55:10', NULL, NULL, '2026-11-03 20:02:15');
INSERT INTO `ssl_sys_user` (`id`, `username`, `password`, `real_name`, `role_code`, `status`, `last_login_time`, `last_login_ip`, `failed_attempts`, `locked_until`, `token_version`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`) VALUES (3, 'keyman3', '$2a$10$UnxLvi4PXVz9kXu/onfjremQOjyZg7a394BIZxkTRLAlDt5JObSPe', '密钥保管人丙', 'KEY_ADMIN', 1, '2026-11-05 16:57:08', '0:0:0:0:0:0:0:1', 0, NULL, 0, NULL, '系统', '2026-11-03 13:55:10', NULL, NULL, '2026-11-05 16:57:08');
INSERT INTO `ssl_sys_user` (`id`, `username`, `password`, `real_name`, `role_code`, `status`, `last_login_time`, `last_login_ip`, `failed_attempts`, `locked_until`, `token_version`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`) VALUES (4, 'keyman4', '$2a$10$UnxLvi4PXVz9kXu/onfjremQOjyZg7a394BIZxkTRLAlDt5JObSPe', '密钥保管人丁', 'KEY_ADMIN', 1, NULL, NULL, 0, NULL, 0, NULL, '系统', '2026-11-03 13:55:10', NULL, NULL, '2026-11-03 13:55:10');
INSERT INTO `ssl_sys_user` (`id`, `username`, `password`, `real_name`, `role_code`, `status`, `last_login_time`, `last_login_ip`, `failed_attempts`, `locked_until`, `token_version`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`) VALUES (5, 'keyman5', '$2a$10$UnxLvi4PXVz9kXu/onfjremQOjyZg7a394BIZxkTRLAlDt5JObSPe', '密钥保管人戊', 'KEY_ADMIN', 1, NULL, NULL, 0, NULL, 0, NULL, '系统', '2026-11-03 13:55:10', NULL, NULL, '2026-11-03 13:55:10');
INSERT INTO `ssl_sys_user` (`id`, `username`, `password`, `real_name`, `role_code`, `status`, `last_login_time`, `last_login_ip`, `failed_attempts`, `locked_until`, `token_version`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`) VALUES (2117495840921632769, 'admin', '$2a$10$At2qmy4OnQQ9ZR9DVQ7.tuwRH03VuHFEr/sNQVvgkuWuozUbJVAgq', '系统管理员', 'ADMIN', 1, '2026-11-05 18:50:01', '0:0:0:0:0:0:0:1', 0, NULL, 0, NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-05 18:50:01');

SET FOREIGN_KEY_CHECKS=1;
