-- 领域：02-机构与接入（公司·系统·人员·客户端·变更单）
-- 库：ssl_ca    表数：8（现有 5 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_ca_company  CA公司注册表（多根CA域隔离）
-- ----------------------------
CREATE TABLE `ssl_ca_company` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `uscc` varchar(18) NOT NULL COMMENT '统一社会信用代码（GB 32100）：公司唯一标识 + 登记唯一键',
  `company_name` varchar(64) NOT NULL COMMENT '公司名称（展示与新根CA CN用）',
  `subject_o` varchar(128) NOT NULL COMMENT '证书主体O（公司受控，根/子CA DN 的 O 字段，全局唯一）',
  `algorithm` varchar(32) NOT NULL DEFAULT 'SM2' COMMENT '根CA算法：RSA2048 / SM2（建公司时定，SUB_CA 跟随根）',
  `status` varchar(16) NOT NULL DEFAULT 'ACTIVE' COMMENT '状态：ACTIVE-启用 SUSPENDED-暂停 CLOSED-关闭',
  `org_type` varchar(16) NOT NULL DEFAULT 'HOSPITAL' COMMENT '机构类型：HOSPITAL-本院公司域（建独立根CA） EXTERNAL-外部机构（仅台账归属，不建根CA）',
  `contact` varchar(64) DEFAULT NULL COMMENT '联系人姓名',
  `contact_phone` varchar(32) DEFAULT NULL COMMENT '联系人手机号（前端展示做掩码）',
  `description` varchar(500) DEFAULT NULL COMMENT '备注',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_uscc` (`uscc`),
  UNIQUE KEY `uk_subject_o` (`subject_o`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA公司注册表（多根CA域隔离）';

-- ----------------------------
-- ssl_ca_system  公司下的业务系统台账（证书归属单元；不再与二级CA一一绑定）
-- ----------------------------
CREATE TABLE `ssl_ca_system` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司（统一社会信用代码）',
  `system_name` varchar(128) NOT NULL COMMENT '系统名称（= 证书主体 O；公司内唯一，禁止路径分隔符）',
  `system_code` varchar(64) DEFAULT NULL COMMENT '系统编码（公司内唯一，如 HIS/PACS/YB_FRONT）',
  `system_type` varchar(16) NOT NULL DEFAULT 'OTHER' COMMENT '类型：HIS-院内业务 INSURANCE-医保平台 PREPOSITORY-前置机 SETTLEMENT-结算 DEVICE-设备 OTHER-其他',
  `allowed_usages` varchar(128) NOT NULL DEFAULT 'PERSON_SIGN,DEVICE_COMM,SERVER_TLS' COMMENT '允许的证书用途（逗号分隔）：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS',
  `deploy_mode` varchar(16) DEFAULT NULL COMMENT '部署方式：LOCAL-本地 CLOUD-云上',
  `deploy_location` varchar(128) DEFAULT NULL COMMENT '部署位置（机房/云区域）',
  `counterparty` varchar(128) DEFAULT NULL COMMENT '对接方（如国家医疗保障信息平台）',
  `external_issued` tinyint NOT NULL DEFAULT '0' COMMENT '证书是否由外部CA签发：1-外部签发（如医保前置机证书由国家医保统一PKI签发，本平台只登记台账与到期提醒，不得用本域SUB_CA签发） 0-本平台签发',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `description` varchar(500) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（写入时快照）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_system_company_name` (`company_uscc`,`system_name`),
  UNIQUE KEY `uk_system_company_code` (`company_uscc`,`system_code`),
  KEY `idx_system_company` (`company_uscc`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司下的业务系统台账（证书归属单元；二级CA按公司域建一张，不随系统自动建）';

-- ----------------------------
-- ssl_api_client  外部系统 API 客户端（HIS 等；公司绑定+随机凭证）
-- ----------------------------
CREATE TABLE `ssl_api_client` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `app_id` varchar(64) NOT NULL COMMENT '随机客户端标识（app_+32位十六进制）',
  `company_uscc` varchar(32) NOT NULL COMMENT '绑定公司：请求公司域由此反查，不信任调用方',
  `client_name` varchar(64) NOT NULL COMMENT '客户端名称（审计展示，如 HIS生产前置）',
  `ip_allowlist` varchar(500) DEFAULT NULL COMMENT '逗号分隔 IP/CIDR（IPv4 CIDR；空=不限来源）',
  `client_cert_sha256` varchar(128) DEFAULT NULL COMMENT 'mTLS 客户端证书 SHA-256 指纹（空=不校验）',
  `secret_version` int NOT NULL DEFAULT '1' COMMENT 'secret 版本（轮换+1，旧 secret 立即失效）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `last_used_at` datetime DEFAULT NULL COMMENT '最近一次认证通过时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '登记人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '登记人真实姓名（写入时快照）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `rotated_at` datetime DEFAULT NULL COMMENT 'secret 最近轮换时间',
  `system_code` varchar(64) DEFAULT NULL COMMENT '系统编码（公司下唯一，如 HIS_CORE/PACS/LIS）',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统中文名（如 HIS 生产核心 / 影像系统）',
  `sign_public_key` varchar(130) DEFAULT NULL COMMENT '调用方SM2签名公钥（130字符hex，04前缀）；非空=非对称验签，空=HMAC共享口令',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_app_id` (`app_id`),
  KEY `idx_client_company` (`company_uscc`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='外部系统 API 客户端（HIS 等；公司绑定+随机凭证）';

-- ----------------------------
-- ssl_company_op_ticket  公司变更审批单（暂停/恢复/关闭/接入密钥重置双人复核；历史 CREATE 单可查）
-- ----------------------------
CREATE TABLE `ssl_company_op_ticket` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `op_no` varchar(32) NOT NULL COMMENT '变更单号（TO+时间戳+随机）',
  `op_type` varchar(20) NOT NULL COMMENT 'SUSPEND-暂停 RESUME-恢复 CLOSE-关闭 RESET_CREDENTIAL-重置接入密钥（CREATE 仅存历史单）',
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '目标公司（统一社会信用代码；历史 CREATE 单为拟登记代码）',
  `company_name` varchar(64) DEFAULT NULL COMMENT '公司名称（历史 CREATE 参数快照/审批展示）',
  `subject_o` varchar(128) DEFAULT NULL COMMENT '证书主体O（历史 CREATE 参数快照）',
  `algorithm` varchar(16) DEFAULT NULL COMMENT '算法（历史 CREATE 参数快照）',
  `contact` varchar(64) DEFAULT NULL COMMENT '联系人（历史 CREATE 参数快照）',
  `contact_phone` varchar(32) DEFAULT NULL COMMENT '联系方式（历史 CREATE 参数快照）',
  `description` varchar(500) DEFAULT NULL COMMENT '说明（历史 CREATE 参数快照）',
  `reason` varchar(255) NOT NULL COMMENT '变更事由（审批依据，必填）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-待审批 EXECUTED-已执行 REJECTED-已驳回 CANCELLED-已撤销',
  `requested_by_user_id` bigint NOT NULL COMMENT '发起人ID（ssl_sys_user.id）',
  `requested_by_name` varchar(64) DEFAULT NULL COMMENT '发起人真实姓名（写入时快照，不回查用户表）',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发起时间',
  `reviewed_by_user_id` bigint DEFAULT NULL COMMENT '审批人ID（ssl_sys_user.id，不得与发起人同一人）',
  `reviewed_by_name` varchar(64) DEFAULT NULL COMMENT '审批人真实姓名（写入时快照）',
  `reviewed_at` datetime DEFAULT NULL COMMENT '审批时间',
  `assignee_user_id` bigint DEFAULT NULL COMMENT '归属处理人ID（ssl_sys_user.id：提交时指定或按积压最少自动分派）',
  `assignee_real_name` varchar(64) DEFAULT NULL COMMENT '归属处理人真实姓名（写入时快照）',
  `review_comment` varchar(500) DEFAULT NULL COMMENT '审批意见（驳回必填）',
  `executed_at` datetime DEFAULT NULL COMMENT '执行时间（批准即执行，同事务）',
  `result_app_id` varchar(64) DEFAULT NULL COMMENT '执行结果：接入 App ID（RESET_CREDENTIAL 及历史 CREATE 单；密钥明文不落库）',
  `result_secret_version` int DEFAULT NULL COMMENT '执行结果：接入密钥版本',
  `receipt_taken_at` datetime DEFAULT NULL COMMENT '接入凭证回执领取时间（一次性，领取后不可再查看）',
  `new_holder_user_ids` varchar(500) DEFAULT NULL COMMENT '新密钥保管人ID名单（REASSIGN_HOLDERS 专用，逗号分隔 ssl_sys_user.id，执行时重新绑定）',
  `new_holder_names` varchar(500) DEFAULT NULL COMMENT '新密钥保管人姓名名单（与 new_holder_user_ids 同序，展示用快照）',
  `voter_user_ids` varchar(500) DEFAULT NULL COMMENT '原密钥保管人ID快照（REASSIGN_HOLDERS 专用，逗号分隔，提交时锁定为投票人）',
  `voter_names` varchar(500) DEFAULT NULL COMMENT '原密钥保管人姓名名单（与 voter_user_ids 同序，展示用快照）',
  `agree_count` int NOT NULL DEFAULT '0' COMMENT '当前同意数（REASSIGN_HOLDERS 专用）',
  `reject_count` int NOT NULL DEFAULT '0' COMMENT '当前驳回数（REASSIGN_HOLDERS 专用）',
  `vote_required` int NOT NULL DEFAULT '4' COMMENT '执行所需同意数（REASSIGN_HOLDERS 专用：5 名原保管人中须超过 3 人同意）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_company_op_no` (`op_no`),
  KEY `idx_company_op_status` (`status`),
  KEY `idx_company_op_company` (`company_uscc`,`op_type`),
  KEY `idx_to_assignee` (`assignee_user_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司变更审批单（暂停/恢复/关闭/接入密钥重置双人复核；历史 CREATE 单可查）';

-- ----------------------------
-- ssl_company_op_vote  公司变更单保管人投票（重新指派保管人原保管人投票）
-- ----------------------------
CREATE TABLE `ssl_company_op_vote` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `ticket_id` bigint NOT NULL COMMENT '关联变更单 id',
  `voter_user_id` bigint NOT NULL COMMENT '投票人ID（ssl_sys_user.id，须在变更单 voter_user_ids 快照内）',
  `voter_real_name` varchar(64) DEFAULT NULL COMMENT '投票人真实姓名（写入时快照，不回查用户表）',
  `decision` varchar(16) NOT NULL COMMENT 'AGREE-同意 REJECT-驳回',
  `comment` varchar(500) DEFAULT NULL COMMENT '投票意见（驳回必填）',
  `voted_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '投票时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_op_vote_ticket_voter` (`ticket_id`,`voter_user_id`),
  KEY `idx_op_vote_ticket` (`ticket_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司变更单保管人投票（重新指派保管人原保管人投票）';

-- ----------------------------
-- ssl_employee  人员档案（证书主体的唯一来源：DN 里的 CN/OU 只从这里取，不从申请单自由文本拼）
-- ----------------------------
CREATE TABLE `ssl_employee` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司（统一社会信用代码）',
  `employee_no` varchar(64) NOT NULL COMMENT '工号（公司内唯一，证书主体 OU）',
  `real_name` varchar(64) NOT NULL COMMENT '姓名（证书主体 CN）',
  `dept_code` varchar(64) DEFAULT NULL COMMENT '科室编码（不进 DN，易变属性）',
  `dept_name` varchar(128) DEFAULT NULL COMMENT '科室名称（快照）',
  `post_name` varchar(64) DEFAULT NULL COMMENT '岗位/职务',
  `title_name` varchar(64) DEFAULT NULL COMMENT '职称',
  `id_card_type` varchar(16) DEFAULT NULL COMMENT '证件类型（居民身份证/护照）',
  `id_card_no_masked` varchar(64) DEFAULT NULL COMMENT '证件号掩码（仅展示后四位，明文不落库）',
  `phone` varchar(32) DEFAULT NULL COMMENT '手机号（展示做掩码）',
  `email` varchar(128) DEFAULT NULL COMMENT '邮箱（证书到期提醒用）',
  `sign_qualified` tinyint NOT NULL DEFAULT '0' COMMENT '1-具备电子签名资格（有在效签名证书且岗位达标） 0-无',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-在职 0-离职（离职即触发签名证书吊销）',
  `source` tinyint NOT NULL DEFAULT '1' COMMENT '来源：1-手工建 2-HIS 同步',
  `last_sync_at` datetime DEFAULT NULL COMMENT '最近同步时间（HIS 主数据为准）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；同步写入为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（同步写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_emp_company_no` (`company_uscc`,`employee_no`) COMMENT '同一公司工号唯一，证书主体不重复建',
  KEY `idx_emp_name` (`company_uscc`,`real_name`) COMMENT '按姓名找人（发证查人）',
  KEY `idx_emp_status` (`company_uscc`,`status`) COMMENT '离职清理/吊销批处理',
  KEY `idx_emp_qualified` (`sign_qualified`,`status`) COMMENT '签名资格抽查'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='人员档案（证书主体权威来源，工号为 OU 锚点）';

-- ----------------------------
-- ssl_company_member  公司成员（账号在公司域里的角色绑定；同一个人可跨公司兼岗）
-- ----------------------------
CREATE TABLE `ssl_company_member` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '公司（统一社会信用代码）',
  `user_id` bigint NOT NULL COMMENT '用户ID（ssl_sys_user.id）',
  `real_name` varchar(64) DEFAULT NULL COMMENT '姓名快照',
  `member_role` varchar(32) NOT NULL COMMENT '公司内角色：COMPANY_ADMIN/COMPANY_APPROVER/OPERATOR/APPROVER/KEY_ADMIN/AUDITOR',
  `is_key_holder` tinyint NOT NULL DEFAULT '0' COMMENT '1-该公司根私钥份额保管人',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-在岗(可用) 0-已移除',
  `joined_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '加入时间',
  `left_at` datetime DEFAULT NULL COMMENT '移出时间',
  `remark` varchar(200) DEFAULT NULL COMMENT '备注',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_member_company_user` (`company_uscc`,`user_id`) COMMENT '一人在一公司只有一条成员记录',
  KEY `idx_member_user` (`user_id`,`status`) COMMENT '登录后取「我能进哪些公司域」',
  KEY `idx_member_role` (`company_uscc`,`member_role`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司成员与公司内角色绑定';

-- ----------------------------
-- ssl_api_credential_history  接入凭证轮换历史（密钥本体不落库，只留版本与指纹）
-- ----------------------------
CREATE TABLE `ssl_api_credential_history` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `app_id` varchar(64) NOT NULL COMMENT '客户端标识（ssl_api_client.app_id）',
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司',
  `client_name` varchar(64) DEFAULT NULL COMMENT '客户端名称快照',
  `secret_version` int NOT NULL COMMENT '密钥版本号（轮换后 +1，旧版本立即失效）',
  `change_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-初次发放 2-主动轮换 3-疑似泄露重置 4-停用作废',
  `sign_type` varchar(16) DEFAULT NULL COMMENT '凭证形态：HMAC/SM2',
  `sign_key_fingerprint` varchar(128) DEFAULT NULL COMMENT '签名公钥指纹（SM2 场景，用于核对是否本人密钥）',
  `effective_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生效时间',
  `invalid_at` datetime DEFAULT NULL COMMENT '失效时间（NULL=当前有效）',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID（ssl_sys_user.id）',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照',
  `ticket_id` bigint DEFAULT NULL COMMENT '关联变更单ID（ssl_company_op_ticket，RESET_CREDENTIAL 单）',
  `remark` varchar(200) DEFAULT NULL COMMENT '变更说明',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '记录时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_cred_app_version` (`app_id`,`secret_version`),
  KEY `idx_cred_company` (`company_uscc`,`effective_at`),
  KEY `idx_cred_ticket` (`ticket_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='接入凭证轮换历史（只留版本与指纹，密钥明文永不落库；流水表不挂通用审计列）';

