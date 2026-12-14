-- 领域：03-证书申请（RA受理·审核·指派·材料·批量）
-- 库：ssl_ca    表数：6（现有 2 + 补齐 4）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_cert_application  证书申请单（RA 提交-审核-签发）
-- ----------------------------
CREATE TABLE `ssl_cert_application` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `apply_no` varchar(32) NOT NULL COMMENT '申请单号',
  `applicant_name` varchar(64) NOT NULL COMMENT '申请人/公司名称',
  `subject_dn` varchar(255) NOT NULL COMMENT '证书主体DN（RFC2253，如 CN=张三,O=医院；只放姓名/公司等稳定身份，科室等易变属性不进DN）',
  `template_id` bigint NOT NULL COMMENT '证书模板ID',
  `system_id` bigint DEFAULT NULL COMMENT '目标业务系统ID（ssl_ca_system.id；必选，签发与台账归属依据）',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT '证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS',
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书申请单（RA 提交-审核-签发）';

-- ----------------------------
-- ssl_application_trail  证书申请单审批轨迹（按步留痕）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书申请单审批轨迹（按步留痕）';

-- ----------------------------
-- ssl_application_attachment  申请材料关联（身份证、授权书、申请表；材料不全不许批准）
-- ----------------------------
CREATE TABLE `ssl_application_attachment` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '受理公司（统一社会信用代码）',
  `application_id` bigint NOT NULL COMMENT '申请单ID（ssl_cert_application.id）',
  `apply_no` varchar(32) DEFAULT NULL COMMENT '申请单号快照（检索用）',
  `attachment_id` bigint NOT NULL COMMENT '附件ID（ssl_sys_attachment.id）',
  `material_type` varchar(32) NOT NULL COMMENT '材料类型：ID_CARD-身份证明 AUTH_LETTER-授权书 APPLY_FORM-申请表 OTHER-其他',
  `required_flag` tinyint NOT NULL DEFAULT '0' COMMENT '1-必传件（缺失阻断提交/批准）',
  `sort_order` int NOT NULL DEFAULT '0' COMMENT '展示顺序',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_app_attach` (`application_id`,`attachment_id`) COMMENT '同一附件不重复挂单',
  KEY `idx_app_attach_app` (`application_id`,`material_type`) COMMENT '详情页按材料类型分区展示',
  KEY `idx_app_attach_company` (`company_uscc`,`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书申请材料关联（必传件缺失阻断审批）';

-- ----------------------------
-- ssl_application_urge  催办记录（申请人催、管理员催，都要能查次数与去向）
-- ----------------------------
CREATE TABLE `ssl_application_urge` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '受理公司',
  `application_id` bigint NOT NULL COMMENT '申请单ID',
  `apply_no` varchar(32) DEFAULT NULL COMMENT '申请单号快照',
  `target_user_id` bigint DEFAULT NULL COMMENT '被催办人ID（当前处理人）',
  `target_real_name` varchar(64) DEFAULT NULL COMMENT '被催办人姓名快照',
  `urge_by_user_id` bigint DEFAULT NULL COMMENT '催办人ID',
  `urge_by_name` varchar(64) DEFAULT NULL COMMENT '催办人姓名快照',
  `urge_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-申请人催办 2-管理员催办 3-系统超时提醒',
  `remark` varchar(200) DEFAULT NULL COMMENT '催办说明',
  `urged_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '催办时间',
  PRIMARY KEY (`id`),
  KEY `idx_urge_app` (`application_id`,`urged_at`) COMMENT '详情页催办时间线',
  KEY `idx_urge_target` (`target_user_id`,`urged_at`) COMMENT '按处理人统计被催次数（积压预警）',
  KEY `idx_urge_company` (`company_uscc`,`urged_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='申请催办记录（流水表不挂通用审计列）';

-- ----------------------------
-- ssl_application_batch  批量申请批次（导入 Excel 一次几十张单，失败行要能回看原因）
-- ----------------------------
CREATE TABLE `ssl_application_batch` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `batch_no` varchar(32) NOT NULL COMMENT '批次号（BT+时间戳+随机）',
  `company_uscc` varchar(32) NOT NULL COMMENT '受理公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（批量统一签发到该系统）',
  `template_id` bigint DEFAULT NULL COMMENT '统一模板ID',
  `source_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-Excel导入 2-接口批量',
  `source_file_name` varchar(256) DEFAULT NULL COMMENT '来源文件名',
  `total_count` int NOT NULL DEFAULT '0' COMMENT '总行数',
  `success_count` int NOT NULL DEFAULT '0' COMMENT '成功行数',
  `fail_count` int NOT NULL DEFAULT '0' COMMENT '失败行数',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-待处理 RUNNING-处理中 DONE-已完成 PART_FAILED-部分失败 CANCELLED-已取消',
  `fail_detail` text COMMENT '失败行明细（行号+原因，JSON）',
  `submitted_by_user_id` bigint DEFAULT NULL COMMENT '提交人ID',
  `submitted_by_name` varchar(64) DEFAULT NULL COMMENT '提交人姓名快照',
  `submitted_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '提交时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_batch_no` (`batch_no`),
  KEY `idx_batch_company` (`company_uscc`,`submitted_at`),
  KEY `idx_batch_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='批量申请批次（导入失败逐行留原因）';

-- ----------------------------
-- ssl_application_assign_log  分派与改派记录（归属到人是准入条件，改派必须留痕）
-- ----------------------------
CREATE TABLE `ssl_application_assign_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '受理公司',
  `application_id` bigint NOT NULL COMMENT '申请单ID',
  `apply_no` varchar(32) DEFAULT NULL COMMENT '申请单号快照',
  `from_user_id` bigint DEFAULT NULL COMMENT '原处理人ID（首次分派为空）',
  `from_real_name` varchar(64) DEFAULT NULL COMMENT '原处理人姓名快照',
  `to_user_id` bigint NOT NULL COMMENT '新处理人ID',
  `to_real_name` varchar(64) DEFAULT NULL COMMENT '新处理人姓名快照',
  `assign_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-提交时指定 2-按积压自动分派 3-改派 4-离职回收重派',
  `assign_reason` varchar(200) DEFAULT NULL COMMENT '分派/改派原因（改派必填）',
  `assigned_by_user_id` bigint DEFAULT NULL COMMENT '操作人ID（自动分派为空）',
  `assigned_by_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照（自动分派写「系统」）',
  `assigned_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '分派时间',
  PRIMARY KEY (`id`),
  KEY `idx_assign_app` (`application_id`,`assigned_at`) COMMENT '详情页分派时间线',
  KEY `idx_assign_to` (`to_user_id`,`assigned_at`) COMMENT '按人统计接单量（积压均衡复盘）'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='申请单分派与改派记录（流水表不挂通用审计列）';

