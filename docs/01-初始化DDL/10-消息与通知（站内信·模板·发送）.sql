-- ============================================================
-- csssl 初始化 DDL · 站内消息
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

-- ----------------------------
-- ssl_message
-- ----------------------------
DROP TABLE IF EXISTS `ssl_message`;
CREATE TABLE `ssl_message` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（统一社会信用代码）',
  `recipient_user_id` bigint NOT NULL COMMENT '接收人ID（ssl_sys_user.id）',
  `recipient_real_name` varchar(64) DEFAULT NULL COMMENT '接收人真实姓名（写入时快照，不回查用户表）',
  `sender_user_id` bigint DEFAULT NULL COMMENT '发送人ID（ssl_sys_user.id；系统自动通知为 NULL）',
  `sender_real_name` varchar(64) DEFAULT NULL COMMENT '发送人真实姓名（系统自动通知写「系统」）',
  `type` varchar(32) NOT NULL COMMENT '消息类型：APP_URGE-催办 APP_SUBMITTED-新待审 APP_APPROVED-审批结果 APP_REJECTED-驳回通知 APP_ISSUED-已签发',
  `title` varchar(200) NOT NULL COMMENT '消息标题',
  `content` varchar(1000) DEFAULT NULL COMMENT '消息正文',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '关联业务：CERT_APPLICATION',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '关联业务ID（申请单id）',
  `read_flag` tinyint NOT NULL DEFAULT '0' COMMENT '0-未读 1-已读',
  `read_at` datetime DEFAULT NULL COMMENT '阅读时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_msg_recipient` (`recipient_user_id`,`read_flag`),
  KEY `idx_msg_company` (`company_uscc`,`recipient_user_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276362800308226 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='站内信/消息中心';
