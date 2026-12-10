-- 领域：10-消息与通知（站内信·模板·发送）
-- 库：ssl_ca    表数：3（现有 1 + 补齐 2）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_message  站内信/消息中心
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='站内信/消息中心';

-- ----------------------------
-- ssl_notify_template  通知模板（站内信/短信/邮件的文案集中管理，不在代码里拼字符串）
-- ----------------------------
CREATE TABLE `ssl_notify_template` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `template_code` varchar(64) NOT NULL COMMENT '模板编码（APP_APPROVED / CERT_EXPIRE_30 / CERT_REVOKED）',
  `template_name` varchar(100) NOT NULL COMMENT '模板名称',
  `channel` varchar(16) NOT NULL DEFAULT 'SITE' COMMENT '渠道：SITE-站内信 SMS-短信 MAIL-邮件',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '业务类型：CERT_APPLICATION/CERT_OP/COMPANY_OP/CERT_EXPIRE/RISK',
  `title_tpl` varchar(200) DEFAULT NULL COMMENT '标题模板（${变量} 占位）',
  `content_tpl` varchar(2000) NOT NULL COMMENT '正文模板（${变量} 占位）',
  `variables` varchar(500) DEFAULT NULL COMMENT '可用变量清单（applyNo/subjectCn/validTo）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `builtin` tinyint NOT NULL DEFAULT '0' COMMENT '1-内置（不可删，可改文案）',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_notify_tpl_code` (`template_code`,`channel`) COMMENT '同一模板编码在不同渠道各有一条',
  KEY `idx_notify_tpl_biz` (`biz_type`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='通知模板（多渠道路由的文案源）';

-- ----------------------------
-- ssl_notify_send_log  通知发送记录（短信要计费、邮件会进垃圾箱：发没发出去必须有据）
-- ----------------------------
CREATE TABLE `ssl_notify_send_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `template_code` varchar(64) DEFAULT NULL COMMENT '模板编码',
  `channel` varchar(16) NOT NULL DEFAULT 'SITE' COMMENT '渠道：SITE/SMS/MAIL',
  `recipient_user_id` bigint DEFAULT NULL COMMENT '接收人ID（外部收件人可为空）',
  `recipient_name` varchar(64) DEFAULT NULL COMMENT '接收人姓名快照',
  `recipient_address_masked` varchar(128) DEFAULT NULL COMMENT '收件地址掩码（手机号 138****8888 / 邮箱首尾）',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '业务类型',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '业务ID',
  `title` varchar(200) DEFAULT NULL COMMENT '实际标题',
  `content` varchar(1000) DEFAULT NULL COMMENT '实际正文',
  `send_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待发 1-已发 2-失败',
  `retry_count` int NOT NULL DEFAULT '0' COMMENT '重试次数',
  `provider_msg_id` varchar(128) DEFAULT NULL COMMENT '通道回执ID（短信/邮件服务商）',
  `error_msg` varchar(300) DEFAULT NULL COMMENT '失败原因',
  `sent_at` datetime DEFAULT NULL COMMENT '发送时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_notify_status` (`send_status`,`created_at`) COMMENT '失败重投',
  KEY `idx_notify_recipient` (`recipient_user_id`,`created_at`) COMMENT '按人看通知轨迹',
  KEY `idx_notify_biz` (`biz_type`,`biz_id`) COMMENT '单据详情页的通知记录',
  KEY `idx_notify_company` (`company_uscc`,`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='通知发送记录（含通道回执；流水表不挂通用审计列）';

