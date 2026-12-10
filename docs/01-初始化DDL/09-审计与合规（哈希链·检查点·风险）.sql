-- 领域：09-审计与合规（哈希链·检查点·风险）
-- 库：ssl_ca    表数：4（现有 1 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_audit_log  CA管理操作审计日志
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA管理操作审计日志';

-- ----------------------------
-- ssl_audit_checkpoint  审计哈希链检查点（按批封存链头，验签只验检查点+抽样，不用全表扫）
-- ----------------------------
CREATE TABLE `ssl_audit_checkpoint` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `batch_no` varchar(32) NOT NULL COMMENT '检查点批次号（CK+日期+序号）',
  `start_log_id` bigint NOT NULL COMMENT '本批起始审计记录ID',
  `end_log_id` bigint NOT NULL COMMENT '本批结束审计记录ID',
  `start_at` datetime(6) NOT NULL COMMENT '本批起始时间',
  `end_at` datetime(6) NOT NULL COMMENT '本批结束时间',
  `record_count` int NOT NULL DEFAULT '0' COMMENT '记录数',
  `head_sign` varchar(256) DEFAULT NULL COMMENT '链头签名（本批第一条 prev_sign）',
  `tail_sign` varchar(256) DEFAULT NULL COMMENT '链尾签名（本批最后一条 sign）',
  `chain_hash` varchar(128) DEFAULT NULL COMMENT '本批链哈希（SHA-256，跨批串联）',
  `archive_path` varchar(512) DEFAULT NULL COMMENT '归档文件路径（审计冷备）',
  `verify_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-未验 1-通过 2-断链(篡改嫌疑)',
  `verified_at` datetime DEFAULT NULL COMMENT '最近验签时间',
  `verifier_user_id` bigint DEFAULT NULL COMMENT '验签人ID（定时任务为 NULL）',
  `verifier_name` varchar(64) DEFAULT NULL COMMENT '验签人姓名快照',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_ck_batch_no` (`batch_no`),
  KEY `idx_ck_range` (`company_uscc`,`start_log_id`,`end_log_id`) COMMENT '按审计记录ID定位所属批次',
  KEY `idx_ck_time` (`end_at`) COMMENT '按时间取最近检查点'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='审计哈希链检查点（分批封存，支撑抽查式验签）';

-- ----------------------------
-- ssl_audit_export_task  审计导出任务（等保/监管检查要交材料，导出动作本身也要留痕）
-- ----------------------------
CREATE TABLE `ssl_audit_export_task` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `task_no` varchar(32) NOT NULL COMMENT '任务号（EX+时间戳+随机）',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `query_condition` text COMMENT '查询条件快照（JSON：时间范围/操作类型/操作人）',
  `export_format` varchar(16) NOT NULL DEFAULT 'CSV' COMMENT '导出格式：CSV/XLSX/PDF',
  `record_count` int NOT NULL DEFAULT '0' COMMENT '导出条数',
  `file_path` varchar(512) DEFAULT NULL COMMENT '导出文件路径',
  `file_md5` varchar(32) DEFAULT NULL COMMENT '文件 MD5（交付存证）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-排队 RUNNING-生成中 DONE-可下载 FAILED-失败 EXPIRED-已过期',
  `fail_reason` varchar(300) DEFAULT NULL COMMENT '失败原因',
  `requested_by_user_id` bigint DEFAULT NULL COMMENT '申请人ID',
  `requested_by_name` varchar(64) DEFAULT NULL COMMENT '申请人姓名快照',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '申请时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `expire_at` datetime DEFAULT NULL COMMENT '下载失效时间（默认 7 天）',
  `download_count` int NOT NULL DEFAULT '0' COMMENT '下载次数',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_audit_exp_no` (`task_no`),
  KEY `idx_audit_exp_status` (`status`,`requested_at`) COMMENT '取待生成任务',
  KEY `idx_audit_exp_company` (`company_uscc`,`requested_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='审计导出任务（材料交付与导出留痕）';

-- ----------------------------
-- ssl_risk_event   安全风险事件（连续爆破、异地登录、批量吊销、私钥异常动用：要有人认领处置）
-- ----------------------------
CREATE TABLE `ssl_risk_event` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `event_type` varchar(32) NOT NULL COMMENT '事件类型：LOGIN_BRUTE_FORCE-连续登录失败 OFFSHORE_LOGIN-异地登录 MASS_REVOKE-批量吊销 UNAUTHORIZED_OP-越权操作 KEY_ACCESS_ABNORMAL-私钥异常动用 ISSUE_ABNORMAL-异常签发',
  `risk_level` tinyint NOT NULL DEFAULT '2' COMMENT '风险等级：1-低 2-中 3-高',
  `title` varchar(200) NOT NULL COMMENT '事件标题（列表展示）',
  `detail` varchar(1000) DEFAULT NULL COMMENT '事件详情（命中规则与数据快照）',
  `subject_user_id` bigint DEFAULT NULL COMMENT '相关用户ID',
  `subject_name` varchar(64) DEFAULT NULL COMMENT '相关用户姓名快照',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '关联业务类型',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '关联业务ID',
  `source_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `rule_code` varchar(64) DEFAULT NULL COMMENT '命中规则编码（风控规则可配）',
  `status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待处置 1-处理中 2-已处置 3-已忽略',
  `handler_user_id` bigint DEFAULT NULL COMMENT '处置人ID',
  `handler_name` varchar(64) DEFAULT NULL COMMENT '处置人姓名快照',
  `handled_at` datetime DEFAULT NULL COMMENT '处置时间',
  `handle_remark` varchar(500) DEFAULT NULL COMMENT '处置说明',
  `occurred_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发生时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_risk_status_level` (`status`,`risk_level`,`occurred_at`) COMMENT '待处置按等级倒序展示',
  KEY `idx_risk_type` (`event_type`,`occurred_at`) COMMENT '按类型统计（哪类风险在涨）',
  KEY `idx_risk_company` (`company_uscc`,`occurred_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='安全风险事件（风控命中与处置闭环）';

