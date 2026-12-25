-- ============================================================
-- csssl 初始化 DDL · 证书生命周期操作单
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

-- ----------------------------
-- ssl_cert_op_ticket
-- ----------------------------
DROP TABLE IF EXISTS `ssl_cert_op_ticket`;
CREATE TABLE `ssl_cert_op_ticket` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '受理公司（NULL=存量单根域历史证书的操作单）',
  `op_no` varchar(32) NOT NULL COMMENT '操作单号（CO+时间戳+随机，同申请单号规则）',
  `op_type` varchar(16) NOT NULL COMMENT '操作类型：REVOKE-吊销 SUSPEND-挂起 UNSUSPEND-解除挂起 RENEW-证书更新 REKEY-密钥更新',
  `cert_id` bigint NOT NULL COMMENT '目标证书ID',
  `cert_serial_hex` varchar(64) NOT NULL COMMENT '目标证书序列号（发起时快照，列表检索用）',
  `cert_subject_cn` varchar(255) NOT NULL COMMENT '目标证书主体CN（发起时快照）',
  `reason` varchar(255) DEFAULT NULL COMMENT '操作原因（RFC 5280 吊销/挂起原因码；解除挂起无需）',
  `validity_days` int DEFAULT NULL COMMENT '新有效期天数（RENEW/REKEY 操作单专用，批准后按此天数重签）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT '状态：PENDING-待审批 EXECUTED-已执行 REJECTED-已驳回 CANCELLED-已撤销',
  `requested_by_user_id` bigint NOT NULL COMMENT '发起人ID（ssl_sys_user.id）',
  `requested_by_name` varchar(64) DEFAULT NULL COMMENT '发起人真实姓名（写入时快照，不回查用户表）',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发起时间',
  `reviewed_by_user_id` bigint DEFAULT NULL COMMENT '审批人ID（ssl_sys_user.id，不得与发起人同一人）',
  `reviewed_by_name` varchar(64) DEFAULT NULL COMMENT '审批人真实姓名（写入时快照）',
  `reviewed_at` datetime DEFAULT NULL COMMENT '审批时间',
  `assignee_user_id` bigint DEFAULT NULL COMMENT '归属处理人ID（ssl_sys_user.id：提交时指定或按积压最少自动分派）',
  `assignee_real_name` varchar(64) DEFAULT NULL COMMENT '归属处理人真实姓名（写入时快照）',
  `review_comment` varchar(500) DEFAULT NULL COMMENT '审批意见（驳回必填）',
  `executed_at` datetime DEFAULT NULL COMMENT '实际执行进 CRL/OCSP 的时间（批准即执行，同事务）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_op_no` (`op_no`),
  KEY `idx_cert` (`cert_id`),
  KEY `idx_status` (`status`),
  KEY `idx_co_assignee` (`assignee_user_id`,`status`)
) ENGINE=InnoDB AUTO_INCREMENT=2132322166895669251 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书操作审批单（吊销/挂起/更新/重签双人复核）';
