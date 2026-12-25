-- ============================================================
-- csssl 初始化 DDL · 证书台账与模板
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

-- ----------------------------
-- ssl_cert_template
-- ----------------------------
DROP TABLE IF EXISTS `ssl_cert_template`;
CREATE TABLE `ssl_cert_template` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `template_code` varchar(32) NOT NULL COMMENT '模板编码：SERVER_COMM-公司通信/DOCTOR_SIGN-医生签名/SUB_CA-二级CA',
  `template_name` varchar(64) NOT NULL COMMENT '模板名称',
  `cert_type` varchar(16) NOT NULL COMMENT '证书类型：SERVER/CLIENT/SUB_CA',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT 'PERSON_SIGN/DEVICE_COMM/SERVER_TLS',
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
) ENGINE=InnoDB AUTO_INCREMENT=2117495840984547333 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书模板（GM/T 0034 §5.3.4）';

-- ----------------------------
-- ssl_ca_cert
-- ----------------------------
DROP TABLE IF EXISTS `ssl_ca_cert`;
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
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度(证书主体O);ROOT为NULL',
  `system_id` bigint DEFAULT NULL COMMENT '所属业务系统ID',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT 'PERSON_SIGN/DEVICE_COMM/SERVER_TLS/OTHER',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_serial` (`serial_hex`),
  KEY `idx_type_status` (`cert_type`,`status`),
  KEY `idx_subject` (`subject_cn`),
  KEY `idx_valid_to` (`valid_to`),
  KEY `idx_company` (`company_uscc`,`status`),
  KEY `idx_company_serial` (`company_uscc`,`serial_hex`),
  KEY `idx_cert_system_usage` (`company_uscc`,`system_id`,`cert_usage`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276363580448771 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA证书总账（根CA+签发证书）';
