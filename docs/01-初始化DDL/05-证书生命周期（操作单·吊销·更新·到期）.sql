-- 领域：05-证书生命周期（操作单·吊销·更新·到期）
-- 库：ssl_ca    表数：4（现有 1 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_cert_op_ticket  证书操作审批单（吊销/挂起/更新/重签双人复核）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书操作审批单（吊销/挂起/更新/重签双人复核）';

-- ----------------------------
-- ssl_cert_revoke_record  吊销/挂起事实表（进 CRL 的唯一依据，一张证书可多次挂起-恢复）
-- ----------------------------
CREATE TABLE `ssl_cert_revoke_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（CRL 按系统发布，吊销必须带系统）',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `subject_cn` varchar(200) DEFAULT NULL COMMENT '主体CN快照',
  `action` varchar(16) NOT NULL COMMENT '动作：REVOKE-吊销 SUSPEND-挂起 UNSUSPEND-解除挂起',
  `reason_code` tinyint DEFAULT NULL COMMENT 'RFC 5280 吊销原因码 0-10（keyCompromise 等）',
  `reason_text` varchar(200) DEFAULT NULL COMMENT '原因说明（业务侧填写）',
  `effective_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生效时间（写入 CRL 的 revocationDate）',
  `expect_unhold_at` datetime DEFAULT NULL COMMENT '预计解除挂起时间（挂起时填，到期提醒）',
  `ticket_id` bigint DEFAULT NULL COMMENT '来源操作单ID（ssl_cert_op_ticket.id）',
  `op_no` varchar(32) DEFAULT NULL COMMENT '操作单号快照',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID（系统自动吊销为 NULL）',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照（自动写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '记录时间',
  PRIMARY KEY (`id`),
  KEY `idx_rev_cert` (`cert_id`,`effective_at`) COMMENT '证书详情页生命周期时间线',
  KEY `idx_rev_company_time` (`company_uscc`,`effective_at`) COMMENT '按公司统计吊销量',
  KEY `idx_rev_serial` (`serial_hex`) COMMENT '序列号直查（OCSP/CRL 比对）',
  KEY `idx_rev_action` (`action`,`effective_at`) COMMENT '挂起未恢复的超期巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书吊销/挂起事实（CRL 条目来源；不可变流水表不挂通用审计列）';

-- ----------------------------
-- ssl_cert_renew_record  更新/重签溯源（新证换旧证必须能一路追回，不能只剩两条孤立证书）
-- ----------------------------
CREATE TABLE `ssl_cert_renew_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `renew_type` varchar(16) NOT NULL COMMENT 'RENEW-证书更新(同密钥) REKEY-密钥更新(换密钥) REISSUE-重签发(补办)',
  `old_cert_id` bigint NOT NULL COMMENT '旧证书ID',
  `old_serial_hex` varchar(64) NOT NULL COMMENT '旧序列号',
  `old_valid_to` datetime DEFAULT NULL COMMENT '旧证书到期时间',
  `new_cert_id` bigint DEFAULT NULL COMMENT '新证书ID（签发前为空）',
  `new_serial_hex` varchar(64) DEFAULT NULL COMMENT '新序列号',
  `new_valid_from` datetime DEFAULT NULL COMMENT '新证书生效时间',
  `new_valid_to` datetime DEFAULT NULL COMMENT '新证书到期时间',
  `ticket_id` bigint DEFAULT NULL COMMENT '来源操作单ID',
  `op_no` varchar(32) DEFAULT NULL COMMENT '操作单号快照',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照',
  `renewed_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '更新时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_renew_old` (`old_cert_id`),
  KEY `idx_renew_new` (`new_cert_id`),
  KEY `idx_renew_company_time` (`company_uscc`,`renewed_at`),
  KEY `idx_renew_serial` (`old_serial_hex`,`new_serial_hex`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书更新/重签溯源（旧证→新证）';

-- ----------------------------
-- ssl_cert_expire_task  到期提醒任务（30/15/7/1 天四档，续期闭环到人）
-- ----------------------------
CREATE TABLE `ssl_cert_expire_task` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `subject_cn` varchar(200) DEFAULT NULL COMMENT '主体CN快照',
  `valid_to` datetime NOT NULL COMMENT '到期时间（快照，重签后任务作废）',
  `remind_stage` tinyint NOT NULL COMMENT '提醒档位（天）：30/15/7/1',
  `remind_channel` varchar(16) NOT NULL DEFAULT 'SITE' COMMENT '渠道：SITE/SMS/MAIL',
  `sent_flag` tinyint NOT NULL DEFAULT '0' COMMENT '1-已发送',
  `sent_at` datetime DEFAULT NULL COMMENT '发送时间',
  `handler_user_id` bigint DEFAULT NULL COMMENT '接手人ID（谁在续期）',
  `handler_name` varchar(64) DEFAULT NULL COMMENT '接手人姓名快照',
  `handle_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待处理 1-已续期 2-确认停用 3-已忽略',
  `handle_remark` varchar(200) DEFAULT NULL COMMENT '处理说明',
  `handled_at` datetime DEFAULT NULL COMMENT '处理时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_expire_cert_stage` (`cert_id`,`remind_stage`) COMMENT '同一证书同一档位只提醒一次',
  KEY `idx_expire_due` (`sent_flag`,`valid_to`) COMMENT '到期扫描取待发任务',
  KEY `idx_expire_company` (`company_uscc`,`handle_status`) COMMENT '按公司看未闭环到期项'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书到期提醒任务（四档提醒 + 续期闭环）';

