-- ============================================================
-- csssl 初始化 DDL · 机构与接入（公司·系统·客户端·公司变更单）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

-- ----------------------------
-- ssl_ca_company
-- ----------------------------
DROP TABLE IF EXISTS `ssl_ca_company`;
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
) ENGINE=InnoDB AUTO_INCREMENT=2133084659716792323 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA公司注册表（多根CA域隔离）';

-- ----------------------------
-- ssl_ca_system
-- ----------------------------
DROP TABLE IF EXISTS `ssl_ca_system`;
CREATE TABLE `ssl_ca_system` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司（统一社会信用代码）',
  `system_name` varchar(128) NOT NULL COMMENT '系统名称（= 证书主体 O；公司内唯一，禁止路径分隔符）',
  `system_code` varchar(64) DEFAULT NULL COMMENT '系统编码（公司内唯一）',
  `system_type` varchar(16) NOT NULL DEFAULT 'OTHER' COMMENT 'HIS/INSURANCE/PREPOSITORY/SETTLEMENT/DEVICE/OTHER',
  `deploy_mode` varchar(16) DEFAULT NULL COMMENT 'LOCAL/CLOUD',
  `deploy_location` varchar(128) DEFAULT NULL COMMENT '部署位置',
  `counterparty` varchar(128) DEFAULT NULL COMMENT '对接方',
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
) ENGINE=InnoDB AUTO_INCREMENT=2133084670127054854 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司下的系统（证书域单元，每系统一张专属二级CA）';

-- ----------------------------
-- ssl_api_client
-- ----------------------------
DROP TABLE IF EXISTS `ssl_api_client`;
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
) ENGINE=InnoDB AUTO_INCREMENT=2133084670194163715 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='外部系统 API 客户端（HIS 等；公司绑定+随机凭证）';

-- ----------------------------
-- ssl_company_op_ticket
-- ----------------------------
DROP TABLE IF EXISTS `ssl_company_op_ticket`;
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
-- ssl_company_op_vote
-- ----------------------------
DROP TABLE IF EXISTS `ssl_company_op_vote`;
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
