-- 领域：07-吊销发布（CRL·OCSP）
-- 库：ssl_ca    表数：4（现有 1 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_crl_state  CRL发布状态（多实例一致性，取代crl-state.json）
-- ----------------------------
CREATE TABLE `ssl_crl_state` (
  `id` bigint NOT NULL DEFAULT '1' COMMENT '固定单行(id=1)：全库唯一CRL发布状态',
  `crl_number` bigint NOT NULL DEFAULT '0' COMMENT '当前CRL编号（单调递增，仅内容变化时递增）',
  `fingerprint` varchar(64) DEFAULT NULL COMMENT '上次发布CRL内容指纹（吊销集合SHA-256，判重：集合未变则复用编号不递增）',
  `this_update` datetime(6) DEFAULT NULL COMMENT '上次发布时间',
  `next_update` datetime(6) DEFAULT NULL COMMENT '下次强制更新时间',
  `delta_base_number` bigint DEFAULT NULL COMMENT '增量CRL指向的基础全量编号',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；首建行由系统自动创建为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统自动创建写「系统」）',
  `created_at` datetime(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6) COMMENT '修改时间',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（统一社会信用代码；每公司独立CRL发布状态行）',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（证书主体O）；CRL 按(company_uscc,system_name)独立发布',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_crl_state_company_system` (`company_uscc`,`system_name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CRL发布状态（多实例一致性，取代crl-state.json）';

-- ----------------------------
-- ssl_crl   CRL 发布历史（每发布一次留一份，编号单调递增，历史 CRL 不可改）
-- ----------------------------
CREATE TABLE `ssl_crl` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（每公司每系统独立 CRL）',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（证书主体O）',
  `ca_cert_id` bigint DEFAULT NULL COMMENT '签发该 CRL 的 CA 证书ID',
  `crl_number` bigint NOT NULL COMMENT 'CRL 编号（单调递增）',
  `crl_type` varchar(16) NOT NULL DEFAULT 'FULL' COMMENT 'FULL-全量 DELTA-增量',
  `base_number` bigint DEFAULT NULL COMMENT '增量 CRL 指向的全量编号（FULL 为空）',
  `this_update` datetime(6) NOT NULL COMMENT '本期发布时间',
  `next_update` datetime(6) NOT NULL COMMENT '下期发布时间（CDP 客户端按此刷新）',
  `entry_count` int NOT NULL DEFAULT '0' COMMENT '条目数',
  `fingerprint` varchar(64) DEFAULT NULL COMMENT '内容指纹（吊销集合 SHA-256，判重与对账用）',
  `crl_pem` mediumtext NOT NULL COMMENT 'CRL DER/PEM 原文（对外发布用）',
  `publish_channel` varchar(16) NOT NULL DEFAULT 'HTTP' COMMENT '发布渠道：HTTP/FILE/LDAP',
  `published_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发布时间',
  `publisher_user_id` bigint DEFAULT NULL COMMENT '发布人ID（定时任务为 NULL）',
  `publisher_name` varchar(64) DEFAULT NULL COMMENT '发布人姓名快照（自动发布写「系统」）',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_crl_no` (`company_uscc`,`system_name`,`crl_type`,`crl_number`) COMMENT '同域同类型编号唯一',
  KEY `idx_crl_pub_time` (`published_at`) COMMENT '按发布时间取最新一份',
  KEY `idx_crl_company` (`company_uscc`,`system_name`,`this_update`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CRL 发布历史（每期一份，不可改；流水表不挂通用审计列）';

-- ----------------------------
-- ssl_crl_entry   CRL 条目（哪张证、什么原因、何时进 CRL：OCSP 与 CRL 共用同一份事实）
-- ----------------------------
CREATE TABLE `ssl_crl_entry` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度',
  `crl_id` bigint NOT NULL COMMENT '所属 CRL 发布记录ID',
  `crl_number` bigint NOT NULL COMMENT 'CRL 编号',
  `cert_id` bigint DEFAULT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `reason_code` tinyint DEFAULT NULL COMMENT 'RFC 5280 吊销原因码',
  `revoked_at` datetime NOT NULL COMMENT '吊销时间（写入 CRL 的 revocationDate）',
  `revoke_record_id` bigint DEFAULT NULL COMMENT '吊销事实ID（ssl_cert_revoke_record.id）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '入库时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_crl_entry` (`crl_id`,`serial_hex`) COMMENT '同一份 CRL 里一条序列号只出现一次',
  KEY `idx_entry_serial` (`company_uscc`,`serial_hex`) COMMENT '按序列号查是否已吊销（OCSP 快路径）',
  KEY `idx_entry_cert` (`cert_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CRL 条目（CRL 与 OCSP 共用吊销事实；不可变表不挂通用审计列）';

-- ----------------------------
-- ssl_ocsp_request_log   OCSP 响应查询日志（业务系统每次验签都会打，按天统计与慢查询定位）
-- ----------------------------
CREATE TABLE `ssl_ocsp_request_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '请求方公司域（按 appId 反查，匿名为 default）',
  `app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId（对外接口通道）',
  `serial_hex` varchar(64) DEFAULT NULL COMMENT '被查询证书序列号',
  `request_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-GET 2-POST',
  `cert_status` varchar(16) DEFAULT NULL COMMENT '响应结论：GOOD/REVOKED/UNKNOWN',
  `result_code` varchar(16) NOT NULL DEFAULT 'SUCCESSFUL' COMMENT 'OCSP 响应码：SUCCESSFUL/MALFORMED_REQUEST/INTERNAL_ERROR/TRY_LATER/UNAUTHORIZED',
  `response_ms` int DEFAULT NULL COMMENT '响应耗时（毫秒）',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '请求时间',
  PRIMARY KEY (`id`),
  KEY `idx_ocsp_serial` (`serial_hex`,`requested_at`) COMMENT '某张证书被查频率（泄露排查）',
  KEY `idx_ocsp_time` (`requested_at`) COMMENT '按小时聚合 QPS 与耗时',
  KEY `idx_ocsp_app` (`app_id`,`requested_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='OCSP 查询日志（高频流水表，按时间分区/定期归档；不挂通用审计列）';

