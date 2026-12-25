-- ============================================================
-- csssl 初始化 DDL · 证书申请（RA受理·审批轨迹）
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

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
