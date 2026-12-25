-- ============================================================
-- csssl 初始化 DDL · 审计日志
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

-- ----------------------------
-- ssl_audit_log
-- ----------------------------
DROP TABLE IF EXISTS `ssl_audit_log`;
CREATE TABLE `ssl_audit_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `user_id` bigint DEFAULT NULL COMMENT '操作人ID（ssl_sys_user.id；系统/对外API通道为 NULL）',
  `real_name` varchar(64) DEFAULT NULL COMMENT '操作人真实姓名（展示口径，写入时快照，不回查用户表）',
  `action` varchar(32) NOT NULL COMMENT '操作：LOGIN/LOGOUT/CA_INIT/CERT_ISSUE/CERT_CSR_ISSUE/CERT_REVOKE/CERT_DOWNLOAD/CRL_DOWNLOAD',
  `target` varchar(128) DEFAULT NULL COMMENT '操作对象（证书ID/序列号等）',
  `prev_id` bigint DEFAULT NULL COMMENT '哈希链前驱记录ID（首条为NULL）',
  `detail` varchar(500) DEFAULT NULL COMMENT '操作详情',
  `ip` varchar(64) DEFAULT NULL COMMENT '操作来源IP',
  `sign` varchar(256) DEFAULT NULL COMMENT '审计签名（SM3withSM2 hex，防篡改）',
  `prev_sign` varchar(256) DEFAULT NULL COMMENT '哈希链：上一条审计记录的签名值',
  `sign_ver` tinyint NOT NULL DEFAULT '2' COMMENT '防篡改签名口径版本：1-旧（canonical 含登录账号，账号列已删除故不可再逐行验签）2-新（canonical 含 user_id）',
  `created_at` datetime(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) COMMENT '操作时间（微秒精度，审计签名 canonical 含 .SSSSSS，须与列精度严格一致防舍入偏差）',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '操作归属公司（统一社会信用代码；default=无在营公司时的兜底）',
  PRIMARY KEY (`id`),
  KEY `idx_action_time` (`action`,`created_at`),
  KEY `idx_user_time` (`user_id`,`created_at`),
  KEY `idx_company_time` (`company_uscc`,`created_at`)
) ENGINE=InnoDB AUTO_INCREMENT=2136297270675525634 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA管理操作审计日志';
