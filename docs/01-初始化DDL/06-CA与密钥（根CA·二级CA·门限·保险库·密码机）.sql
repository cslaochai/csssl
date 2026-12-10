-- 领域：06-CA与密钥（根CA·二级CA·门限·保险库·密码机）
-- 库：ssl_ca    表数：9（现有 4 + 补齐 5）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_ca_subca_ticket  二级CA重建申请单（3-of-5 保管人审批，批准后粘贴份额加载根私钥重建）
-- ----------------------------
CREATE TABLE `ssl_ca_subca_ticket` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `op_no` varchar(32) NOT NULL COMMENT '申请单号（RK+时间戳+随机）',
  `company_uscc` varchar(18) NOT NULL COMMENT '目标公司（统一社会信用代码）',
  `company_name` varchar(64) DEFAULT NULL COMMENT '公司名称（快照展示）',
  `reason` varchar(255) NOT NULL COMMENT '重建事由（审批依据，必填）',
  `requested_by_user_id` bigint NOT NULL COMMENT '发起人ID（ssl_sys_user.id）',
  `requested_by_name` varchar(64) DEFAULT NULL COMMENT '发起人真实姓名（写入时快照，不回查用户表）',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发起时间',
  `threshold` int NOT NULL DEFAULT '3' COMMENT '审批放行阈值（3-of-5 中任意 3 人）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-待审批 APPROVED-已批准 REJECTED-已驳回 CANCELLED-已撤销 EXECUTED-已执行',
  `approved_count` int NOT NULL DEFAULT '0' COMMENT '已同意人数',
  `rejected_count` int NOT NULL DEFAULT '0' COMMENT '已驳回人数',
  `executed_at` datetime DEFAULT NULL COMMENT '执行时间（批准并重建完成后填写）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_subca_op_no` (`op_no`),
  KEY `idx_subca_status` (`status`),
  KEY `idx_subca_company` (`company_uscc`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='二级CA重建申请单（3-of-5 保管人审批，批准后粘贴份额加载根私钥重建）';

-- ----------------------------
-- ssl_ca_subca_approval  二级CA重建申请单逐人审批记录（5 名保管人各投一票）
-- ----------------------------
CREATE TABLE `ssl_ca_subca_approval` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `ticket_id` bigint NOT NULL COMMENT '关联申请单 id',
  `approver_user_id` bigint NOT NULL COMMENT '审批人ID（ssl_sys_user.id，须为该公司 5 名保管人之一）',
  `approver_real_name` varchar(64) DEFAULT NULL COMMENT '审批人真实姓名（写入时快照，不回查用户表）',
  `decision` varchar(16) NOT NULL COMMENT 'APPROVED-同意 REJECTED-驳回',
  `comment` varchar(500) DEFAULT NULL COMMENT '审批意见（驳回必填）',
  `share_json` text COMMENT '审批人提交的根私钥份额（秘钥片）JSON（index/total/threshold/yHex）；3 名保管人通过即收集到 ≥3 份用于执行重建解封根私钥',
  `decided_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '审批时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_approval_ticket_approver` (`ticket_id`,`approver_user_id`),
  KEY `idx_approval_ticket` (`ticket_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='二级CA重建申请单逐人审批记录（5 名保管人各投一票）';

-- ----------------------------
-- ssl_company_key_share  根私钥门限份额保管人绑定（5 份份额 × 5 名指定保管人）
-- ----------------------------
CREATE TABLE `ssl_company_key_share` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(18) NOT NULL COMMENT '公司标识（统一社会信用代码）',
  `share_index` int NOT NULL COMMENT '份额编号（1~5，与 Shamir 拆分顺序一致）',
  `holder_user_id` bigint NOT NULL COMMENT '份额保管人ID（ssl_sys_user.id，建根时指定，一人一份）',
  `holder_real_name` varchar(64) DEFAULT NULL COMMENT '保管人真实姓名（写入时快照，不回查用户表）',
  `share_json` text NOT NULL COMMENT '该保管人持有的份额 JSON（Shamir.Share：index/total/threshold/yHex）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '绑定人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '绑定人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '绑定时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_share_company_idx` (`company_uscc`,`share_index`),
  UNIQUE KEY `uk_share_company_holder` (`company_uscc`,`holder_user_id`),
  KEY `idx_share_holder` (`holder_user_id`),
  KEY `idx_share_company` (`company_uscc`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='根私钥门限份额保管人绑定（5 份份额 × 5 名指定保管人）';

-- ----------------------------
-- ssl_key_vault  密钥保险库（私钥 SM4 密文落库，替代原 key.pem.enc 文件形态）
-- ----------------------------
CREATE TABLE `ssl_key_vault` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '公司域（统一社会信用代码）；NULL=平台级保险库（TSA/审计签名/接入密钥）',
  `rel_dir` varchar(128) NOT NULL COMMENT '保险库相对目录（root/subca/tsa/audit-sign/issued/{serial}），沿用原文件路径语义',
  `name` varchar(64) NOT NULL COMMENT '密钥名（key/pub）',
  `cipher_hex` text NOT NULL COMMENT 'SM4 加密后的私钥 PEM（hex 密文）；主密钥（KEK）不入库，走 SSL_MASTER_KEY 或 master.key 文件',
  `kek_id` varchar(64) DEFAULT NULL COMMENT '加密本行密文所用的 KEK 指纹；NULL=存量行，按当前生效 KEK 解释',
  `sealed` tinyint NOT NULL DEFAULT '0' COMMENT '1-已封存离线（对应原 .sealed 文件态） 0-在线',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '入库人ID（ssl_sys_user.id；建根/自动轮换为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '入库人真实姓名（系统自动写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_vault_entry` (`company_uscc`,`rel_dir`,`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密钥保险库（私钥 SM4 密文落库，替代原 key.pem.enc 文件形态）';

-- ----------------------------
-- ssl_ca_root  根CA与二级CA档案（CA 层级台账：一张证书是不是CA、谁签的、门限几选几）
-- ----------------------------
CREATE TABLE `ssl_ca_root` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（default=平台默认域）',
  `ca_level` tinyint NOT NULL COMMENT '层级：1-根CA 2-二级CA(SUB_CA)',
  `ca_name` varchar(64) NOT NULL COMMENT 'CA 名称（如 湘雅医院根CA / HIS接入二级CA）',
  `subject_dn` varchar(500) NOT NULL COMMENT '主体DN（RFC2253）',
  `cert_id` bigint NOT NULL COMMENT 'CA 证书ID（ssl_ca_cert.id）',
  `serial_hex` varchar(64) NOT NULL COMMENT 'CA 证书序列号',
  `algorithm` varchar(32) NOT NULL DEFAULT 'SM2' COMMENT '算法：SM2 / RSA2048',
  `key_length` int DEFAULT NULL COMMENT '密钥长度（位）',
  `fingerprint_sha256` varchar(128) DEFAULT NULL COMMENT '证书指纹（SHA-256），跨库比对用',
  `valid_from` datetime NOT NULL COMMENT '生效时间',
  `valid_to` datetime NOT NULL COMMENT '到期时间',
  `share_threshold` tinyint DEFAULT NULL COMMENT '私钥门限（3-of-5 的 3，仅根CA）',
  `share_total` tinyint DEFAULT NULL COMMENT '私钥份额总数（3-of-5 的 5，仅根CA）',
  `vault_id` bigint DEFAULT NULL COMMENT '私钥保险库条目ID（在线态）',
  `parent_ca_id` bigint DEFAULT NULL COMMENT '上级CA档案ID（二级CA指向根CA）',
  `status` varchar(16) NOT NULL DEFAULT 'ACTIVE' COMMENT 'ACTIVE-在用 RETIRED-已退役（停止签发） REVOKED-已吊销',
  `retired_at` datetime DEFAULT NULL COMMENT '退役时间',
  `remark` varchar(500) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（建CA时写操作人，自动建为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（自动建写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_ca_root_cert` (`cert_id`),
  KEY `idx_ca_root_company_level` (`company_uscc`,`ca_level`,`status`) COMMENT '按公司取当前在用根/二级CA',
  KEY `idx_ca_root_serial` (`serial_hex`),
  KEY `idx_ca_root_parent` (`parent_ca_id`) COMMENT '根下的二级CA列表'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA 层级档案（根CA / 二级CA，含门限参数与状态）';

-- ----------------------------
-- ssl_key_rotation  密钥轮换记录（TSA/审计签名/接入密钥都轮换，轮换必须可追溯）
-- ----------------------------
CREATE TABLE `ssl_key_rotation` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '所属公司（平台级密钥为 NULL）',
  `key_scope` varchar(16) NOT NULL COMMENT '密钥域：ROOT/SUB_CA/TSA/AUDIT_SIGN/API/ISSUED',
  `rotation_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-定期轮换 2-应急轮换(疑似泄露) 3-算法升级',
  `old_vault_id` bigint DEFAULT NULL COMMENT '旧密钥保险库条目ID',
  `old_fingerprint` varchar(128) DEFAULT NULL COMMENT '旧密钥/证书指纹',
  `new_vault_id` bigint DEFAULT NULL COMMENT '新密钥保险库条目ID',
  `new_fingerprint` varchar(128) DEFAULT NULL COMMENT '新密钥/证书指纹',
  `reason` varchar(500) DEFAULT NULL COMMENT '轮换事由',
  `impact_note` varchar(500) DEFAULT NULL COMMENT '影响说明（历史签名是否仍可验、需重签范围）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-待执行 RUNNING-执行中 DONE-已完成 FAILED-失败',
  `started_at` datetime DEFAULT NULL COMMENT '开始时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照（自动轮换写「系统」）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_rot_scope` (`key_scope`,`created_at`) COMMENT '按密钥域看轮换历史',
  KEY `idx_rot_company` (`company_uscc`,`key_scope`),
  KEY `idx_rot_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密钥轮换记录（旧指纹→新指纹，影响面留档）';

-- ----------------------------
-- ssl_key_access_log  私钥访问留痕（解封、读取、导出：门限签名的每一次动用都要有据）
-- ----------------------------
CREATE TABLE `ssl_key_access_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '所属公司（平台级为 NULL）',
  `vault_id` bigint DEFAULT NULL COMMENT '保险库条目ID',
  `key_scope` varchar(16) NOT NULL COMMENT '密钥域：ROOT/SUB_CA/TSA/AUDIT_SIGN/ISSUED',
  `action` varchar(16) NOT NULL COMMENT '动作：READ-读取解密 SEAL-封存 UNSEAL-解封 EXPORT-导出 ROTATE-轮换',
  `ticket_id` bigint DEFAULT NULL COMMENT '授权依据单据（SUBCA 重建单/变更单）',
  `reason` varchar(500) DEFAULT NULL COMMENT '动用事由',
  `share_provided` tinyint NOT NULL DEFAULT '0' COMMENT '1-本次为门限份额重组后解封',
  `share_count` tinyint DEFAULT NULL COMMENT '实际使用份额数',
  `result` tinyint NOT NULL DEFAULT '1' COMMENT '1-成功 0-失败',
  `fail_reason` varchar(200) DEFAULT NULL COMMENT '失败原因（份额不匹配/KEK 不一致）',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `accessed_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '访问时间',
  PRIMARY KEY (`id`),
  KEY `idx_keyacc_company_time` (`company_uscc`,`accessed_at`) COMMENT '按公司查私钥动用轨迹',
  KEY `idx_keyacc_vault` (`vault_id`,`accessed_at`),
  KEY `idx_keyacc_action` (`action`,`accessed_at`) COMMENT '解封/导出专项巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='私钥访问审计流水（流水表不挂通用审计列）';

-- ----------------------------
-- ssl_crypto_device  密码机/加密服务（国密合规要求根私钥最终落密码机，软件模式仅开发用）
-- ----------------------------
CREATE TABLE `ssl_crypto_device` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '所属公司（平台级为 NULL）',
  `device_code` varchar(64) NOT NULL COMMENT '设备编码',
  `device_name` varchar(100) NOT NULL COMMENT '设备名称',
  `device_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-软件密码模块 2-硬件密码机(HSM) 3-云KMS',
  `vendor` varchar(64) DEFAULT NULL COMMENT '厂商（江南天安/三未信安/阿里云KMS）',
  `model` varchar(64) DEFAULT NULL COMMENT '型号',
  `endpoint` varchar(200) DEFAULT NULL COMMENT '服务地址（IP:端口 或 KMS Endpoint）',
  `slot_no` int DEFAULT NULL COMMENT '密码机槽位/密钥索引',
  `algorithm_support` varchar(100) DEFAULT NULL COMMENT '支持算法（SM2/SM3/SM4/RSA）',
  `key_scope` varchar(16) DEFAULT NULL COMMENT '承载密钥域：ROOT/SUB_CA/TSA',
  `health_status` tinyint NOT NULL DEFAULT '1' COMMENT '1-正常 0-异常 2-未知',
  `last_check_at` datetime DEFAULT NULL COMMENT '最近健康检查时间',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `remark` varchar(500) DEFAULT NULL COMMENT '说明（证书、序列号、接入方式）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_device_code` (`device_code`),
  KEY `idx_device_company` (`company_uscc`,`device_type`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密码机/加密服务台账（软件与硬件两种承载）';

-- ----------------------------
-- ssl_share_handover  份额移交记录（保管人离职/调岗，份额换手必须有人签字留痕）
-- ----------------------------
CREATE TABLE `ssl_share_handover` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(18) NOT NULL COMMENT '公司（统一社会信用代码）',
  `share_index` int NOT NULL COMMENT '份额编号（1~5）',
  `from_holder_user_id` bigint DEFAULT NULL COMMENT '原保管人ID（首次绑定为空）',
  `from_holder_name` varchar(64) DEFAULT NULL COMMENT '原保管人姓名快照',
  `to_holder_user_id` bigint NOT NULL COMMENT '新保管人ID',
  `to_holder_name` varchar(64) DEFAULT NULL COMMENT '新保管人姓名快照',
  `handover_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-离职交接 2-调岗 3-重新指派保管人 4-保管人停用回收',
  `ticket_id` bigint DEFAULT NULL COMMENT '依据单据（REASSIGN_HOLDERS 变更单）',
  `vault_reencrypted` tinyint NOT NULL DEFAULT '0' COMMENT '1-份额已按新保管人重新加密落库',
  `handover_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '移交时间',
  `operator_user_id` bigint DEFAULT NULL COMMENT '经办人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '经办人姓名快照',
  `remark` varchar(500) DEFAULT NULL COMMENT '交接说明',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_handover_company` (`company_uscc`,`share_index`,`handover_at`) COMMENT '按公司看某一份份额的完整换手链',
  KEY `idx_handover_to` (`to_holder_user_id`),
  KEY `idx_handover_ticket` (`ticket_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='根私钥份额移交记录（流水表不挂通用审计列）';

