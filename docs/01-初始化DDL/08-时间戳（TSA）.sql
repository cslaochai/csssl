-- 领域：08-时间戳（TSA）
-- 库：ssl_ca    表数：3（现有 0 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_tsa_config   时间戳服务配置（一个域一套 TSA 策略：摘要算法、策略 OID、签名证书）
-- ----------------------------
CREATE TABLE `ssl_tsa_config` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（default=平台默认 TSA 域）',
  `tsa_name` varchar(64) NOT NULL COMMENT 'TSA 名称（展示与令牌 tsa 字段）',
  `policy_oid` varchar(64) DEFAULT NULL COMMENT '时间戳策略 OID（RFC 3161 policy 字段）',
  `digest_algorithm` varchar(16) NOT NULL DEFAULT 'SM3' COMMENT '摘要算法：SM3/SHA-256',
  `cert_id` bigint DEFAULT NULL COMMENT 'TSA 签名证书ID（ssl_ca_cert.id）',
  `serial_hex` varchar(64) DEFAULT NULL COMMENT 'TSA 签名证书序列号',
  `vault_id` bigint DEFAULT NULL COMMENT 'TSA 私钥保险库条目ID（可再生的密钥，丢失即重建换公钥）',
  `clock_source` varchar(64) DEFAULT NULL COMMENT '授时源（NTP 地址；合规要求可信时间源）',
  `accuracy_seconds` int DEFAULT NULL COMMENT '时间精度声明（秒）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `effective_from` datetime DEFAULT NULL COMMENT '生效时间',
  `effective_to` datetime DEFAULT NULL COMMENT '失效时间（TSA 证书轮换时改）',
  `remark` varchar(500) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tsa_company` (`company_uscc`) COMMENT '一个公司域一套在效 TSA 配置',
  KEY `idx_tsa_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='时间戳（TSA）服务配置';

-- ----------------------------
-- ssl_tsa_token    时间戳令牌（签出的时间戳必须可回验，令牌原文存档到期）
-- ----------------------------
CREATE TABLE `ssl_tsa_token` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `token_no` varchar(64) NOT NULL COMMENT '令牌编号（内部流水号）',
  `data_hash` varchar(128) NOT NULL COMMENT '原文摘要（hex）',
  `digest_algorithm` varchar(16) NOT NULL DEFAULT 'SM3' COMMENT '摘要算法',
  `tsa_serial_number` varchar(64) DEFAULT NULL COMMENT '令牌内 serialNumber（RFC 3161）',
  `gen_time` datetime(6) NOT NULL COMMENT '令牌生成时间（可信时间）',
  `tsa_cert_id` bigint DEFAULT NULL COMMENT '签名 TSA 证书ID',
  `token_der_base64` longtext COMMENT '令牌 DER 的 Base64（回验与再下载用）',
  `verify_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-未验 1-验签通过 2-验签失败',
  `verified_at` datetime DEFAULT NULL COMMENT '最近验签时间',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '绑定业务：AUDIT_LOG/CERT_ISSUE/ELECTRONIC_SIGN',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '绑定业务ID',
  `request_app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId（对外通道）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '入库时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tsa_token_no` (`token_no`),
  KEY `idx_tsa_token_hash` (`data_hash`) COMMENT '按原文摘要找回时间戳（重复取戳去重）',
  KEY `idx_tsa_token_biz` (`biz_type`,`biz_id`),
  KEY `idx_tsa_token_gen` (`gen_time`) COMMENT '按时间归档到冷存储'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='时间戳令牌存档（不可变表不挂通用审计列）';

-- ----------------------------
-- ssl_tsa_request_log   时间戳请求日志（失败原因按错误码归类，别只留一行 500）
-- ----------------------------
CREATE TABLE `ssl_tsa_request_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '所属公司',
  `app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId',
  `data_hash` varchar(128) DEFAULT NULL COMMENT '原文摘要',
  `digest_algorithm` varchar(16) DEFAULT NULL COMMENT '摘要算法',
  `data_size` int DEFAULT NULL COMMENT '原文大小（字节）',
  `result` tinyint NOT NULL DEFAULT '1' COMMENT '1-成功 0-失败',
  `error_code` varchar(32) DEFAULT NULL COMMENT '失败码：BAD_ALG/DATA_TOO_LARGE/TIME_NOT_AVAILABLE/UNAUTHORIZED',
  `error_msg` varchar(300) DEFAULT NULL COMMENT '失败描述',
  `token_id` bigint DEFAULT NULL COMMENT '成功时对应的令牌ID',
  `response_ms` int DEFAULT NULL COMMENT '响应耗时（毫秒）',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '请求时间',
  PRIMARY KEY (`id`),
  KEY `idx_tsareq_time` (`requested_at`) COMMENT '按时间统计成功率',
  KEY `idx_tsareq_result` (`result`,`error_code`) COMMENT '失败原因归类',
  KEY `idx_tsareq_app` (`app_id`,`requested_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='时间戳请求日志（高频流水，定期归档；不挂通用审计列）';

