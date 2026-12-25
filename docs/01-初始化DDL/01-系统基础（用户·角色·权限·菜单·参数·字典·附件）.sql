-- ============================================================
-- csssl 初始化 DDL · 系统基础（用户·角色·权限）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

-- ----------------------------
-- ssl_sys_role
-- ----------------------------
DROP TABLE IF EXISTS `ssl_sys_role`;
CREATE TABLE `ssl_sys_role` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `role_code` varchar(32) NOT NULL COMMENT '角色编码：预置角色为 ADMIN/OPERATOR/...（枚举固化不可改）；自定义角色由后台自建（builtin=0）',
  `role_name` varchar(64) NOT NULL COMMENT '角色名称（可维护）',
  `role_desc` varchar(500) DEFAULT NULL COMMENT '职责说明（对应 GM/T 0034 分权职责）',
  `sort_order` int NOT NULL DEFAULT '0' COMMENT '排序号（升序）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用（停用后该角色账号不可登录）',
  `builtin` tinyint NOT NULL DEFAULT '1' COMMENT '1-法定内置预置角色（不可删）0-自定义角色（可增删）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；预置角色播种为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_role_code` (`role_code`)
) ENGINE=InnoDB AUTO_INCREMENT=2117495840321847298 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='管理角色档案（预置角色不可删，自定义角色可增删）';

-- ----------------------------
-- ssl_role_perm
-- ----------------------------
DROP TABLE IF EXISTS `ssl_role_perm`;
CREATE TABLE `ssl_role_perm` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `role_code` varchar(32) NOT NULL COMMENT '角色编码',
  `perm_code` varchar(64) NOT NULL COMMENT '权限点：menu:xxx 页面菜单 / cert:revoke 等操作权限',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '授权人ID（ssl_sys_user.id；DDL 播种为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '授权人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_role_perm` (`role_code`,`perm_code`),
  KEY `idx_perm_code` (`perm_code`)
) ENGINE=InnoDB AUTO_INCREMENT=2132309497123725319 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='角色-权限点授权（保存/读取双向与法定上限取交集）';

-- ----------------------------
-- ssl_sys_user
-- ----------------------------
DROP TABLE IF EXISTS `ssl_sys_user`;
CREATE TABLE `ssl_sys_user` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `username` varchar(64) NOT NULL COMMENT '登录账号',
  `password` varchar(128) NOT NULL COMMENT 'BCrypt密码哈希',
  `real_name` varchar(64) NOT NULL COMMENT '姓名',
  `role_code` varchar(32) NOT NULL DEFAULT 'ADMIN' COMMENT '角色编码',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-禁用',
  `last_login_time` datetime DEFAULT NULL COMMENT '最近登录时间',
  `last_login_ip` varchar(64) DEFAULT NULL COMMENT '最近登录IP',
  `failed_attempts` int NOT NULL DEFAULT '0' COMMENT '连续登录失败次数（成功后清零）',
  `locked_until` datetime DEFAULT NULL COMMENT '锁定截止时间（NULL=未锁定）',
  `token_version` int NOT NULL DEFAULT '0' COMMENT '会话版本号：口令/角色/状态变更时+1，签发JWT携带，拦截器比对不符即401',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；系统自建为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统自建写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_username` (`username`)
) ENGINE=InnoDB AUTO_INCREMENT=2117500000000000027 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA认证中心管理用户';
