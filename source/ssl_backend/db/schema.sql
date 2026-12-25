-- ============================================================
-- csssl 全量建表脚本（28 张表）
-- 由 docs/01-初始化DDL/NN-模块（细分）.sql 合并生成于 2026-12-25 —— 本文件是产物，勿直接改；改结构请改源文件后重跑
-- source/ssl_backend/db/build-from-docs.sh
-- ============================================================
-- 用法：空库执行一遍即可；模块文件内含 DROP TABLE，重复执行会重建表。
-- 口径：无外键、无种子数据；模块文件内含 DROP/CREATE，按「主表 → 明细表」排列。

SET NAMES utf8mb4;


-- ########## 01-系统基础（用户·角色·权限·菜单·参数·字典·附件） ##########

-- ============================================================
-- csssl 初始化 DDL · 系统基础（用户·角色·权限）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_sys_role
-- ----------------------------
DROP TABLE IF EXISTS `ssl_sys_role`;
CREATE TABLE `ssl_sys_role` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `role_code` varchar(32) NOT NULL COMMENT '角色编码：预置角色为 ADMIN/OPERATOR/...（枚举固化不可改）；自定义角色由后台自建（builtin=0）',
  `role_name` varchar(64) NOT NULL COMMENT '角色名称（可维护）',
  `role_desc` varchar(500) DEFAULT NULL COMMENT '职责说明（对应 GM/T 0034 分权职责）',
  `sort_order` int NOT NULL DEFAULT '0' COMMENT '排序号（升序）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用（停用后该角色账号不可登录）',
  `builtin` tinyint NOT NULL DEFAULT '1' COMMENT '1-法定内置预置角色（不可删）0-自定义角色（可增删）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；预置角色播种为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_role_code` (`role_code`)
) ENGINE=InnoDB AUTO_INCREMENT=2117495840321847298 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='管理角色档案（预置角色不可删，自定义角色可增删）';

-- ----------------------------
-- ssl_role_perm
-- ----------------------------
DROP TABLE IF EXISTS `ssl_role_perm`;
CREATE TABLE `ssl_role_perm` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `role_code` varchar(32) NOT NULL COMMENT '角色编码',
  `perm_code` varchar(64) NOT NULL COMMENT '权限点：menu:xxx 页面菜单 / cert:revoke 等操作权限',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '授权人ID（ssl_sys_user.id；DDL 播种为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '授权人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_role_perm` (`role_code`,`perm_code`),
  KEY `idx_perm_code` (`perm_code`)
) ENGINE=InnoDB AUTO_INCREMENT=2132309497123725319 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='角色-权限点授权（保存/读取双向与法定上限取交集）';

-- ----------------------------
-- ssl_sys_user
-- ----------------------------
DROP TABLE IF EXISTS `ssl_sys_user`;
CREATE TABLE `ssl_sys_user` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `username` varchar(64) NOT NULL COMMENT '登录账号',
  `password` varchar(128) NOT NULL COMMENT 'BCrypt密码哈希',
  `real_name` varchar(64) NOT NULL COMMENT '姓名',
  `role_code` varchar(32) NOT NULL DEFAULT 'ADMIN' COMMENT '角色编码',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-禁用',
  `last_login_time` datetime DEFAULT NULL COMMENT '最近登录时间',
  `last_login_ip` varchar(64) DEFAULT NULL COMMENT '最近登录IP',
  `failed_attempts` int NOT NULL DEFAULT '0' COMMENT '连续登录失败次数（成功后清零）',
  `locked_until` datetime DEFAULT NULL COMMENT '锁定截止时间（NULL=未锁定）',
  `token_version` int NOT NULL DEFAULT '0' COMMENT '会话版本号：口令/角色/状态变更时+1，签发JWT携带，拦截器比对不符即401',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；系统自建为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统自建写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_username` (`username`)
) ENGINE=InnoDB AUTO_INCREMENT=2117500000000000027 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA认证中心管理用户';

-- ########## 02-机构与接入（公司·系统·人员·客户端·变更单） ##########

-- ============================================================
-- csssl 初始化 DDL · 机构与接入（公司·系统·客户端·公司变更单）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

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

-- ########## 03-证书申请（RA受理·审核·指派·材料·批量） ##########

-- ============================================================
-- csssl 初始化 DDL · 证书申请（RA受理·审批轨迹）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_cert_application
-- ----------------------------
DROP TABLE IF EXISTS `ssl_cert_application`;
CREATE TABLE `ssl_cert_application` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `apply_no` varchar(32) NOT NULL COMMENT '申请单号',
  `applicant_name` varchar(64) NOT NULL COMMENT '申请人/公司名称',
  `subject_dn` varchar(255) NOT NULL COMMENT '证书主体DN（RFC2253，如 CN=张三,O=医院；只放姓名/公司等稳定身份，科室等易变属性不进DN）',
  `template_id` bigint NOT NULL COMMENT '证书模板ID',
  `system_id` bigint DEFAULT NULL COMMENT '目标业务系统ID',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT '证书用途',
  `subject_type` varchar(16) NOT NULL DEFAULT 'PERSON' COMMENT '申请主体类型（对齐EJBCA End Entity类型）：PERSON-人员签名 DEVICE-设备/端点 SYSTEM-系统服务端',
  `subject_ref` varchar(128) DEFAULT NULL COMMENT '申请主体标识：PERSON-工号（与employee_no同源） DEVICE-主机名/设备序列号 SYSTEM-系统编码',
  `template_snapshot` text COMMENT '批准时固化的证书模板策略JSON（算法/有效期/KeyUsage/EKU/策略OID），签发按快照执行',
  `san` varchar(500) DEFAULT NULL COMMENT 'SAN列表（DNS/IP，逗号分隔）',
  `public_key_pem` mediumtext COMMENT '申请方公钥PEM（自持私钥场景，可为空则由CA在线生成）',
  `description` varchar(500) DEFAULT NULL COMMENT '用途说明',
  `external_system` varchar(64) DEFAULT NULL COMMENT '外部系统标识（API 客户端 appId）',
  `external_request_id` varchar(64) DEFAULT NULL COMMENT '外部系统申请唯一ID（幂等键）',
  `external_request_hash` varchar(64) DEFAULT NULL COMMENT '幂等请求体指纹（SHA-256，同ID异体判冲突）',
  `external_employee_id` varchar(64) DEFAULT NULL COMMENT '外部员工主键（对账用）',
  `external_employee_code` varchar(64) DEFAULT NULL COMMENT '外部门员工号',
  `external_dept_name` varchar(64) DEFAULT NULL COMMENT '外部科室名称（展示用，不进DN）',
  `employee_no` varchar(64) DEFAULT NULL COMMENT '员工编号（主体DN的OU，同公司内唯一识别）',
  `channel` varchar(16) NOT NULL DEFAULT 'WEB' COMMENT '来源渠道：WEB-管理端录入 API-外部系统直连',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT '状态：PENDING-待审核 APPROVED-已批准 REJECTED-已驳回 ISSUED-已签发 CANCELLED-已撤销',
  `applied_by_user_id` bigint DEFAULT NULL COMMENT '提交人ID（ssl_sys_user.id；对外 API 通道无人可指，为 NULL）',
  `applied_by_name` varchar(64) DEFAULT NULL COMMENT '提交人真实姓名（写入时快照；API 通道存客户端名称）',
  `applied_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '提交时间',
  `reviewed_by_user_id` bigint DEFAULT NULL COMMENT '审核人ID（ssl_sys_user.id，不得与提交人同一人）',
  `reviewed_by_name` varchar(64) DEFAULT NULL COMMENT '审核人真实姓名（写入时快照）',
  `reviewed_at` datetime DEFAULT NULL COMMENT '审核时间',
  `assignee_user_id` bigint DEFAULT NULL COMMENT '归属处理人ID（ssl_sys_user.id：提交时指定或按积压最少自动分派；单据只能由本人审核）',
  `assignee_real_name` varchar(64) DEFAULT NULL COMMENT '归属处理人真实姓名（写入时快照，不回查用户表）',
  `review_comment` varchar(500) DEFAULT NULL COMMENT '审核意见',
  `issued_cert_id` bigint DEFAULT NULL COMMENT '签发证书ID',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '受理公司（统一社会信用代码，签发落到该公司根域）',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（证书主体O）；缺省回落公司首个系统',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_apply_no` (`apply_no`),
  UNIQUE KEY `uk_ext_request` (`company_uscc`,`external_system`,`external_request_id`),
  KEY `idx_status` (`status`),
  KEY `idx_app_assignee` (`assignee_user_id`,`status`),
  KEY `idx_applicant` (`applicant_name`),
  KEY `idx_company_employee` (`company_uscc`,`employee_no`,`status`),
  KEY `idx_app_system` (`company_uscc`,`system_name`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276361458130946 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书申请单（RA 提交-审核-签发）';

-- ----------------------------
-- ssl_application_trail
-- ----------------------------
DROP TABLE IF EXISTS `ssl_application_trail`;
CREATE TABLE `ssl_application_trail` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '受理公司（统一社会信用代码；default=存量单根兼容值）',
  `application_id` bigint NOT NULL COMMENT '申请单id',
  `apply_no` varchar(32) DEFAULT NULL COMMENT '申请单号（快照，便于检索）',
  `step` varchar(32) NOT NULL COMMENT '步骤：SUBMIT/ASSIGN/APPROVE/REJECT/ISSUE/CANCEL/URGE',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID（ssl_sys_user.id；对外 API 通道为 NULL）',
  `operator_real_name` varchar(64) DEFAULT NULL COMMENT '操作人真实姓名（写入时快照，不回查用户表）',
  `operator_role` varchar(32) DEFAULT NULL COMMENT '操作人角色编码',
  `from_status` varchar(16) DEFAULT NULL COMMENT '动作前状态',
  `to_status` varchar(16) DEFAULT NULL COMMENT '动作后状态',
  `comment` varchar(500) DEFAULT NULL COMMENT '意见/备注',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_trail_app` (`application_id`),
  KEY `idx_trail_company` (`company_uscc`,`application_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276363647557636 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书申请单审批轨迹（按步留痕）';

-- ########## 04-证书台账（证书·扩展·证书链·密钥·模板·策略） ##########

-- ============================================================
-- csssl 初始化 DDL · 证书台账与模板
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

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

-- ########## 05-证书生命周期（操作单·吊销·更新·到期） ##########

-- ============================================================
-- csssl 初始化 DDL · 证书生命周期操作单
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_cert_op_ticket
-- ----------------------------
DROP TABLE IF EXISTS `ssl_cert_op_ticket`;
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
) ENGINE=InnoDB AUTO_INCREMENT=2132322166895669251 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书操作审批单（吊销/挂起/更新/重签双人复核）';

-- ########## 06-CA与密钥（根CA·二级CA·门限·保险库·密码机） ##########

-- ============================================================
-- csssl 初始化 DDL · CA、门限份额与密钥保险库
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_company_key_share
-- ----------------------------
DROP TABLE IF EXISTS `ssl_company_key_share`;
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
) ENGINE=InnoDB AUTO_INCREMENT=2133084670127054853 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='根私钥门限份额保管人绑定（5 份份额 × 5 名指定保管人）';

-- ----------------------------
-- ssl_ca_subca_ticket
-- ----------------------------
DROP TABLE IF EXISTS `ssl_ca_subca_ticket`;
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
-- ssl_ca_subca_approval
-- ----------------------------
DROP TABLE IF EXISTS `ssl_ca_subca_approval`;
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
-- ssl_key_vault
-- ----------------------------
DROP TABLE IF EXISTS `ssl_key_vault`;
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
) ENGINE=InnoDB AUTO_INCREMENT=17 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密钥保险库（私钥 SM4 密文落库，替代原 key.pem.enc 文件形态）';

-- ########## 07-吊销发布（CRL·OCSP） ##########

-- ============================================================
-- csssl 初始化 DDL · 吊销发布状态
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_crl_state
-- ----------------------------
DROP TABLE IF EXISTS `ssl_crl_state`;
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

-- ########## 08-时间戳（TSA） ##########

-- ============================================================
-- csssl 初始化 DDL · 时间戳（TSA）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- 当前 dev 库与后端代码尚无本模块独立表，保留文件仅为模块编号占位。
-- ============================================================

-- ########## 09-审计与合规（哈希链·检查点·风险） ##########

-- ============================================================
-- csssl 初始化 DDL · 审计日志
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_audit_log
-- ----------------------------
DROP TABLE IF EXISTS `ssl_audit_log`;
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
) ENGINE=InnoDB AUTO_INCREMENT=2136297270675525634 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA管理操作审计日志';

-- ########## 10-消息与通知（站内信·模板·发送） ##########

-- ============================================================
-- csssl 初始化 DDL · 站内消息
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_message
-- ----------------------------
DROP TABLE IF EXISTS `ssl_message`;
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
) ENGINE=InnoDB AUTO_INCREMENT=2135276362800308226 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='站内信/消息中心';

-- ########## 11-接口与外联（推送·调用·对账） ##########

-- ============================================================
-- csssl 初始化 DDL · 接口外联与投递箱
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- ssl_push_outbox
-- ----------------------------
DROP TABLE IF EXISTS `ssl_push_outbox`;
CREATE TABLE `ssl_push_outbox` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `apply_no` varchar(64) NOT NULL COMMENT '证书申请单号',
  `event_type` varchar(32) NOT NULL COMMENT '推送事件',
  `target_url` varchar(500) NOT NULL COMMENT '投递地址',
  `payload` mediumtext NOT NULL COMMENT '请求体正文',
  `attempt` int NOT NULL DEFAULT '0' COMMENT '已投递次数',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING/SENDING/SUCCESS/FAILED/DEAD',
  `next_retry_at` datetime DEFAULT NULL COMMENT '下次投递时间',
  `last_error` varchar(500) DEFAULT NULL COMMENT '最近一次失败原因',
  `last_response` text COMMENT '最近一次响应体',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '公司域',
  `created_by_user_id` bigint DEFAULT NULL,
  `created_by_name` varchar(64) DEFAULT NULL,
  `created_at` datetime NOT NULL,
  `updated_by_user_id` bigint DEFAULT NULL,
  `updated_by_name` varchar(64) DEFAULT NULL,
  `updated_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_outbox_apply_event` (`apply_no`,`event_type`),
  KEY `idx_outbox_due` (`status`,`next_retry_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='对外推送投递箱';

-- ########## 12-工作流（定义·节点·实例·任务·待办） ##########

-- ============================================================
-- csssl 初始化 DDL · 工作流定义与运行时
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================

-- ----------------------------
-- flow_definition
-- ----------------------------
DROP TABLE IF EXISTS `flow_definition`;
CREATE TABLE `flow_definition` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `create_by` varchar(64) DEFAULT NULL COMMENT '创建者',
  `update_by` varchar(64) DEFAULT NULL COMMENT '更新者',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `flow_code` varchar(40) NOT NULL COMMENT '流程编码',
  `flow_name` varchar(100) NOT NULL COMMENT '流程名称',
  `model_value` longtext COMMENT '流程模型（设计器快照）',
  `category` varchar(100) DEFAULT NULL COMMENT '流程分类',
  `version` varchar(20) NOT NULL COMMENT '流程版本',
  `is_publish` tinyint NOT NULL DEFAULT '0' COMMENT '是否发布 0未发布 1已发布 9失效',
  `form_custom` char(1) DEFAULT 'N' COMMENT '表单是否自定义 Y/N',
  `form_path` varchar(100) DEFAULT NULL COMMENT '表单路径',
  `activity_status` tinyint NOT NULL DEFAULT '1' COMMENT '激活状态 0挂起 1激活',
  `listener_type` varchar(100) DEFAULT NULL COMMENT '监听器类型',
  `listener_path` varchar(400) DEFAULT NULL COMMENT '监听器路径',
  `ext` varchar(500) DEFAULT NULL COMMENT '扩展字段',
  PRIMARY KEY (`id`),
  KEY `idx_def_flow_code` (`flow_code`),
  KEY `idx_def_publish` (`is_publish`)
) ENGINE=InnoDB AUTO_INCREMENT=2117495837457137666 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程定义表';

-- ----------------------------
-- flow_node
-- ----------------------------
DROP TABLE IF EXISTS `flow_node`;
CREATE TABLE `flow_node` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `create_by` varchar(64) DEFAULT NULL COMMENT '创建者',
  `update_by` varchar(64) DEFAULT NULL COMMENT '更新者',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `node_type` tinyint NOT NULL DEFAULT '1' COMMENT '节点类型 0开始 1中间 2结束 3互斥网关 4并行网关',
  `definition_id` bigint NOT NULL COMMENT '流程定义id',
  `node_code` varchar(100) NOT NULL COMMENT '节点编码',
  `node_name` varchar(100) DEFAULT NULL COMMENT '节点名称',
  `permission_flag` varchar(200) DEFAULT NULL COMMENT '权限标识，多个用@@分隔',
  `node_ratio` varchar(20) DEFAULT '0' COMMENT '签署比例值',
  `coordinate` varchar(100) DEFAULT NULL COMMENT '坐标',
  `version` varchar(20) NOT NULL COMMENT '版本',
  `any_node_skip` varchar(100) DEFAULT NULL COMMENT '是否可退回任意节点 Y/N',
  `listener_type` varchar(100) DEFAULT NULL COMMENT '监听器类型',
  `listener_path` varchar(400) DEFAULT NULL COMMENT '监听器路径',
  `form_custom` char(1) DEFAULT 'N' COMMENT '表单是否自定义 Y/N',
  `form_path` varchar(100) DEFAULT NULL COMMENT '表单路径',
  `ext` varchar(500) DEFAULT NULL COMMENT '扩展字段',
  PRIMARY KEY (`id`),
  KEY `idx_node_def` (`definition_id`),
  KEY `idx_node_code` (`node_code`)
) ENGINE=InnoDB AUTO_INCREMENT=2117804399920197634 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程节点表';

-- ----------------------------
-- flow_skip
-- ----------------------------
DROP TABLE IF EXISTS `flow_skip`;
CREATE TABLE `flow_skip` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `create_by` varchar(64) DEFAULT NULL COMMENT '创建者',
  `update_by` varchar(64) DEFAULT NULL COMMENT '更新者',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `definition_id` bigint NOT NULL COMMENT '流程定义id',
  `node_id` bigint DEFAULT NULL COMMENT '节点id',
  `now_node_code` varchar(100) NOT NULL COMMENT '当前节点编码',
  `now_node_type` tinyint DEFAULT NULL COMMENT '当前节点类型',
  `next_node_code` varchar(100) NOT NULL COMMENT '下一节点编码',
  `next_node_type` tinyint DEFAULT NULL COMMENT '下一节点类型',
  `skip_name` varchar(100) DEFAULT NULL COMMENT '跳转名称',
  `skip_type` varchar(10) DEFAULT NULL COMMENT '跳转类型 PASS/REJECT',
  `skip_condition` varchar(200) DEFAULT NULL COMMENT '跳转条件',
  `coordinate` varchar(100) DEFAULT NULL COMMENT '坐标',
  PRIMARY KEY (`id`),
  KEY `idx_skip_def` (`definition_id`),
  KEY `idx_skip_now` (`now_node_code`)
) ENGINE=InnoDB AUTO_INCREMENT=2117804399920197637 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='节点跳转关联表';

-- ----------------------------
-- flow_instance
-- ----------------------------
DROP TABLE IF EXISTS `flow_instance`;
CREATE TABLE `flow_instance` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `create_by` varchar(64) DEFAULT NULL COMMENT '创建者',
  `update_by` varchar(64) DEFAULT NULL COMMENT '更新者',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `definition_id` bigint NOT NULL COMMENT '流程定义id',
  `flow_name` varchar(100) DEFAULT NULL COMMENT '流程名称',
  `business_id` varchar(40) NOT NULL COMMENT '业务id',
  `started_by_user_id` bigint DEFAULT NULL COMMENT '发起人用户id',
  `started_by_name` varchar(64) DEFAULT NULL COMMENT '发起人姓名快照',
  `node_type` tinyint NOT NULL DEFAULT '0' COMMENT '当前节点类型',
  `node_code` varchar(40) NOT NULL COMMENT '当前节点编码',
  `node_name` varchar(100) DEFAULT NULL COMMENT '当前节点名称',
  `variable` text COMMENT '任务变量',
  `flow_status` varchar(20) NOT NULL COMMENT '流程状态',
  `activity_status` tinyint NOT NULL DEFAULT '1' COMMENT '激活状态 0挂起 1激活',
  `form_custom` char(1) DEFAULT 'N' COMMENT '表单是否自定义 Y/N',
  `form_path` varchar(100) DEFAULT NULL COMMENT '表单路径',
  `def_json` longtext COMMENT '流程定义快照',
  `ext` varchar(500) DEFAULT NULL COMMENT '扩展字段',
  PRIMARY KEY (`id`),
  KEY `idx_inst_def` (`definition_id`),
  KEY `idx_inst_business` (`business_id`),
  KEY `idx_inst_status` (`flow_status`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276361458130947 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程实例表';

-- ----------------------------
-- flow_task
-- ----------------------------
DROP TABLE IF EXISTS `flow_task`;
CREATE TABLE `flow_task` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `create_by` varchar(64) DEFAULT NULL COMMENT '创建者',
  `update_by` varchar(64) DEFAULT NULL COMMENT '更新者',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `definition_id` bigint NOT NULL COMMENT '流程定义id',
  `instance_id` bigint NOT NULL COMMENT '流程实例id',
  `flow_name` varchar(100) DEFAULT NULL COMMENT '流程名称',
  `business_id` varchar(40) DEFAULT NULL COMMENT '业务id',
  `node_code` varchar(100) NOT NULL COMMENT '节点编码',
  `node_name` varchar(100) DEFAULT NULL COMMENT '节点名称',
  `node_type` tinyint NOT NULL DEFAULT '1' COMMENT '节点类型',
  `flow_status` varchar(20) DEFAULT NULL COMMENT '流程状态',
  `form_custom` char(1) DEFAULT 'N' COMMENT '表单是否自定义 Y/N',
  `form_path` varchar(100) DEFAULT NULL COMMENT '表单路径',
  PRIMARY KEY (`id`),
  KEY `idx_task_inst` (`instance_id`),
  KEY `idx_task_def` (`definition_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276362607370243 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='待办任务表';

-- ----------------------------
-- flow_his_task
-- ----------------------------
DROP TABLE IF EXISTS `flow_his_task`;
CREATE TABLE `flow_his_task` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `definition_id` bigint DEFAULT NULL COMMENT '流程定义id',
  `flow_name` varchar(100) DEFAULT NULL COMMENT '流程名称',
  `instance_id` bigint DEFAULT NULL COMMENT '流程实例id',
  `task_id` bigint DEFAULT NULL COMMENT '任务id',
  `cooperate_type` tinyint DEFAULT '0' COMMENT '协作方式 1审批 2转办 3委派 4会签 5票签 6加签 7减签',
  `business_id` varchar(40) DEFAULT NULL COMMENT '业务id',
  `node_code` varchar(100) DEFAULT NULL COMMENT '节点编码',
  `node_name` varchar(100) DEFAULT NULL COMMENT '节点名称',
  `node_type` tinyint DEFAULT NULL COMMENT '节点类型',
  `target_node_code` varchar(100) DEFAULT NULL COMMENT '目标节点编码',
  `target_node_name` varchar(100) DEFAULT NULL COMMENT '目标节点名称',
  `approver` varchar(80) DEFAULT NULL COMMENT '审批人',
  `collaborator` varchar(80) DEFAULT NULL COMMENT '协作人',
  `skip_type` varchar(10) DEFAULT NULL COMMENT '流转类型 PASS/REJECT/NONE',
  `flow_status` varchar(20) DEFAULT NULL COMMENT '流程状态',
  `message` varchar(500) DEFAULT NULL COMMENT '审批意见',
  `variable` text COMMENT '任务变量',
  `ext` varchar(500) DEFAULT NULL COMMENT '扩展字段',
  `form_custom` char(1) DEFAULT 'N' COMMENT '表单是否自定义 Y/N',
  `form_path` varchar(100) DEFAULT NULL COMMENT '表单路径',
  PRIMARY KEY (`id`),
  KEY `idx_his_inst` (`instance_id`),
  KEY `idx_his_task` (`task_id`),
  KEY `idx_his_def` (`definition_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276363714666498 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='历史任务记录表';

-- ----------------------------
-- flow_user
-- ----------------------------
DROP TABLE IF EXISTS `flow_user`;
CREATE TABLE `flow_user` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT COMMENT '主键id',
  `create_time` datetime DEFAULT NULL COMMENT '创建时间',
  `update_time` datetime DEFAULT NULL COMMENT '更新时间',
  `create_by` varchar(64) DEFAULT NULL COMMENT '创建人',
  `update_by` varchar(64) DEFAULT NULL COMMENT '更新人',
  `tenant_id` varchar(40) DEFAULT NULL COMMENT '租户id',
  `del_flag` char(1) DEFAULT '0' COMMENT '删除标志',
  `type` char(1) NOT NULL COMMENT '人员类型 1审批人 2转办人 3委托人',
  `processed_by` varchar(80) NOT NULL COMMENT '权限人',
  `associated` bigint NOT NULL COMMENT '任务id',
  PRIMARY KEY (`id`),
  KEY `idx_user_associated` (`associated`),
  KEY `idx_user_processed` (`processed_by`)
) ENGINE=InnoDB AUTO_INCREMENT=2135276362607370244 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程用户表';

-- ########## 13-统计与运维（日报·定时任务·备份） ##########

-- ============================================================
-- csssl 初始化 DDL · 统计与运维
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- 当前 dev 库与后端代码尚无本模块独立表，保留文件仅为模块编号占位。
-- ============================================================
