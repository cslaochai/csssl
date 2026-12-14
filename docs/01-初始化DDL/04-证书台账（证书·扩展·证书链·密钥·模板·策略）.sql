-- 领域：04-证书台账（证书·扩展·证书链·密钥·模板·策略）
-- 库：ssl_ca    表数：7（现有 2 + 补齐 5）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_ca_cert  CA证书总账（根CA+签发证书）
-- ----------------------------
CREATE TABLE `ssl_ca_cert` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号（16进制，唯一）',
  `subject_cn` varchar(200) NOT NULL COMMENT '主体CN（颁发给谁）',
  `cert_type` varchar(16) NOT NULL COMMENT '证书类型：ROOT-根CA SUB_CA-二级CA SERVER-服务端 CLIENT-客户端',
  `algorithm` varchar(32) NOT NULL COMMENT '算法：RSA2048 / SM2',
  `issuer_cn` varchar(200) DEFAULT NULL COMMENT '签发者CN（根CA为自身CN）',
  `san` varchar(500) DEFAULT NULL COMMENT 'SAN列表（DNS/IP，逗号分隔）',
  `valid_from` datetime NOT NULL COMMENT '生效时间',
  `valid_to` datetime NOT NULL COMMENT '过期时间',
  `status` varchar(16) NOT NULL DEFAULT 'VALID' COMMENT '状态：VALID-有效 REVOKED-已吊销 EXPIRED-已过期',
  `revoke_reason` varchar(200) DEFAULT NULL COMMENT '吊销原因',
  `revoked_at` datetime DEFAULT NULL COMMENT '吊销时间',
  `cert_pem` mediumtext NOT NULL COMMENT '证书PEM（公钥证书，可入库）',
  `description` varchar(500) DEFAULT NULL COMMENT '用途说明（颁发给哪个子系统/服务）',
  `template_id` bigint DEFAULT NULL COMMENT '签发所用证书模板ID',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；建根/自动轮换等系统自动签发为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统自动签发写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（统一社会信用代码）；default=存量单根兼容值',
  `owner_name` varchar(200) DEFAULT NULL COMMENT '归属单位（院内=公司名，外部对端=对方机构名）',
  `cert_source` varchar(16) NOT NULL DEFAULT 'ISSUED' COMMENT '证书来源：ISSUED=本院签发 IMPORTED=外部导入',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度(证书主体O快照);ROOT为NULL',
  `system_id` bigint DEFAULT NULL COMMENT '所属业务系统ID（ssl_ca_system.id；ROOT为NULL）',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT '证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS OTHER-其他',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_serial` (`serial_hex`),
  KEY `idx_type_status` (`cert_type`,`status`),
  KEY `idx_subject` (`subject_cn`),
  KEY `idx_valid_to` (`valid_to`),
  KEY `idx_company` (`company_uscc`,`status`),
  KEY `idx_company_serial` (`company_uscc`,`serial_hex`),
  KEY `idx_cert_system_usage` (`company_uscc`,`system_id`,`cert_usage`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA证书总账（根CA+签发证书）';

-- ----------------------------
-- ssl_cert_template  证书模板（GM/T 0034 §5.3.4）
-- ----------------------------
CREATE TABLE `ssl_cert_template` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `template_code` varchar(32) NOT NULL COMMENT '模板编码：SERVER_COMM-公司通信/DOCTOR_SIGN-医生签名/SUB_CA-二级CA',
  `template_name` varchar(64) NOT NULL COMMENT '模板名称',
  `cert_type` varchar(16) NOT NULL COMMENT '证书类型：SERVER/CLIENT/SUB_CA',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT '证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS；SUB_CA为空',
  `algorithm` varchar(32) NOT NULL DEFAULT 'SM2' COMMENT '算法：RSA2048 / SM2',
  `validity_days` int NOT NULL DEFAULT '365' COMMENT '默认有效期（天）',
  `key_usage` varchar(64) NOT NULL COMMENT 'KeyUsage：digitalSignature,keyEncipherment,keyCertSign,cRLSign',
  `ext_key_usage` varchar(64) DEFAULT NULL COMMENT 'EKU：serverAuth/clientAuth（SUB_CA 为空）',
  `policy_oid` varchar(64) DEFAULT NULL COMMENT '证书策略OID（GM/T 0015 证书格式扩展）',
  `ca_system_name` varchar(128) DEFAULT NULL COMMENT '绑定的签发CA宿主系统名（对齐DigiCert：一个证书profile对应一张签发CA）；NULL=公司域默认SUB_CA',
  `builtin` tinyint NOT NULL DEFAULT '0' COMMENT '1-内置模板(不可删除) 0-自定义',
  `description` varchar(500) DEFAULT NULL COMMENT '模板说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；内置模板播种为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '归属公司（统一社会信用代码）；NULL=全局模板（所有公司可用）',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_template_code` (`template_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书模板（GM/T 0034 §5.3.4）';

-- ----------------------------
-- ssl_cert_extension  证书扩展明细（KeyUsage/EKU/SAN/CRLDP/AIA 逐条落库，验签与合规核查按行取证）
-- ----------------------------
CREATE TABLE `ssl_cert_extension` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `cert_id` bigint NOT NULL COMMENT '证书ID（ssl_ca_cert.id）',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `ext_oid` varchar(64) NOT NULL COMMENT '扩展 OID（2.5.29.17 / 1.3.6.1.5.5.7.1.1 等）',
  `ext_name` varchar(64) NOT NULL COMMENT '扩展名（SAN/KeyUsage/EKU/CRLDistributionPoints/AIA/PolicyOIDs）',
  `critical` tinyint NOT NULL DEFAULT '0' COMMENT '1-关键扩展',
  `ext_value` text COMMENT '扩展值（文本化，长扩展存结构化字符串）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_cert_ext` (`cert_id`,`ext_oid`) COMMENT '一张证书同一扩展只有一条',
  KEY `idx_ext_serial` (`serial_hex`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书扩展明细（按行取证扩展内容；不可变表不挂通用审计列）';

-- ----------------------------
-- ssl_cert_chain  证书链关系（根→二级CA→终端，链校验与"这张证书归谁签"的权威）
-- ----------------------------
CREATE TABLE `ssl_cert_chain` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `parent_cert_id` bigint DEFAULT NULL COMMENT '上级证书ID（根CA为空）',
  `parent_serial_hex` varchar(64) DEFAULT NULL COMMENT '上级证书序列号',
  `chain_level` tinyint NOT NULL COMMENT '层级：1-根CA 2-二级CA 3-终端证书',
  `chain_depth` tinyint NOT NULL DEFAULT '0' COMMENT '距根的深度（根=0）',
  `chain_path` varchar(500) DEFAULT NULL COMMENT '链路序列号串（根>二级>终端，便于整链一键取回）',
  `verified` tinyint NOT NULL DEFAULT '0' COMMENT '1-链校验通过',
  `verified_at` datetime DEFAULT NULL COMMENT '最近校验时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_chain_cert` (`cert_id`),
  KEY `idx_chain_parent` (`parent_cert_id`,`chain_level`) COMMENT '按上级取子树（重建链时递归）',
  KEY `idx_chain_company_level` (`company_uscc`,`chain_level`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书链关系（根-二级CA-终端三级）';

-- ----------------------------
-- ssl_cert_key  证书密钥档案（公钥指纹 + 私钥是否托管；私钥本体只在 ssl_key_vault）
-- ----------------------------
CREATE TABLE `ssl_cert_key` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `key_algorithm` varchar(32) NOT NULL COMMENT '密钥算法：SM2-256 / RSA-2048',
  `key_length` int DEFAULT NULL COMMENT '密钥长度（位）',
  `public_key_hex` varchar(2000) DEFAULT NULL COMMENT '公钥（SM2 为 04 前缀 130 hex）',
  `public_key_fingerprint` varchar(128) DEFAULT NULL COMMENT '公钥指纹（SHA-256），查重与"同钥多证"识别',
  `key_usage_mask` varchar(64) DEFAULT NULL COMMENT '密钥用途位（转文本，等价 KeyUsage）',
  `private_key_custody` tinyint NOT NULL DEFAULT '0' COMMENT '1-私钥由CA托管（存 ssl_key_vault） 0-申请方自持',
  `vault_id` bigint DEFAULT NULL COMMENT '私钥保险库条目ID（ssl_key_vault.id）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_cert_key_cert` (`cert_id`),
  KEY `idx_cert_key_fp` (`public_key_fingerprint`) COMMENT '同一公钥签发多张证书的排查（应告警）',
  KEY `idx_cert_key_vault` (`vault_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书密钥档案（公钥指纹与托管关系，私钥本体在保险库）';

-- ----------------------------
-- ssl_cert_policy  证书策略 OID 台账（GM/T 0015 策略声明，签发时写进证书策略扩展）
-- ----------------------------
CREATE TABLE `ssl_cert_policy` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `policy_oid` varchar(64) NOT NULL COMMENT '策略 OID（如 1.2.156.112562.2.2.15）',
  `policy_name` varchar(100) NOT NULL COMMENT '策略名称（通用证书策略/二级CA策略）',
  `cert_types` varchar(64) DEFAULT NULL COMMENT '适用证书类型（CSV：SERVER,CLIENT；同一 OID 可被多类模板共用）',
  `cps_uri` varchar(200) DEFAULT NULL COMMENT 'CPS 说明地址（证书策略扩展 qualifier）',
  `user_notice` varchar(500) DEFAULT NULL COMMENT '用户须知文本',
  `standard_ref` varchar(100) DEFAULT NULL COMMENT '依据标准（GM/T 0034-2014 等）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明（KeyUsage/EKU 由模板定义，策略只登记 OID 与 CPS）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_policy_oid` (`policy_oid`),
  KEY `idx_policy_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书策略 OID 台账（策略与模板解耦，模板引用 OID）';

-- ----------------------------
-- ssl_cert_download_log  证书下载/导出记录（私钥与证书的每一次取用都要留痕）
-- ----------------------------
CREATE TABLE `ssl_cert_download_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `subject_cn` varchar(200) DEFAULT NULL COMMENT '主体CN快照',
  `download_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-证书PEM 2-证书DER 3-P7B链 4-私钥 5-整包(zip)',
  `include_private_key` tinyint NOT NULL DEFAULT '0' COMMENT '1-含私钥（高危，需单独权限点）',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照',
  `reason` varchar(200) DEFAULT NULL COMMENT '取用事由',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `downloaded_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '下载时间',
  PRIMARY KEY (`id`),
  KEY `idx_dl_cert` (`cert_id`,`downloaded_at`) COMMENT '证书详情页下载轨迹',
  KEY `idx_dl_company_time` (`company_uscc`,`downloaded_at`) COMMENT '公司域导出审计',
  KEY `idx_dl_private` (`include_private_key`,`downloaded_at`) COMMENT '私钥导出专项巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书下载与导出留痕（含私钥导出专项；流水表不挂通用审计列）';

