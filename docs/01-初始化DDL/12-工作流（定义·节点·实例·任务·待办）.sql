-- 领域：12-工作流（定义·节点·实例·任务·待办）
-- 库：ssl_ca    表数：8（现有 7 + 补齐 1）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- flow_definition  流程定义表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程定义表';

-- ----------------------------
-- flow_node  流程节点表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程节点表';

-- ----------------------------
-- flow_skip  节点跳转关联表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='节点跳转关联表';

-- ----------------------------
-- flow_instance  流程实例表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程实例表';

-- ----------------------------
-- flow_task  待办任务表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='待办任务表';

-- ----------------------------
-- flow_his_task  历史任务记录表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='历史任务记录表';

-- ----------------------------
-- flow_user  流程用户表
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='流程用户表';

-- ----------------------------
-- ssl_workflow_biz  业务单据与流程实例绑定（一类单据一套流程，单据详情页要能直接定位到实例与当前节点）
-- ----------------------------
CREATE TABLE `ssl_workflow_biz` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `biz_type` varchar(32) NOT NULL COMMENT '业务类型：RA_APPLY-证书申请 CERT_OP-证书操作 COMPANY_OP-公司变更 SUBCA_REBUILD-二级CA重建',
  `biz_id` bigint NOT NULL COMMENT '业务单据ID（ssl_cert_application / ssl_cert_op_ticket / ...）',
  `biz_no` varchar(64) DEFAULT NULL COMMENT '业务单号快照（检索用）',
  `definition_id` bigint DEFAULT NULL COMMENT '流程定义ID（flow_definition.id）',
  `instance_id` bigint DEFAULT NULL COMMENT '流程实例ID（flow_instance.id）',
  `flow_code` varchar(40) DEFAULT NULL COMMENT '流程编码（raApplyFlow 等）',
  `current_node_code` varchar(100) DEFAULT NULL COMMENT '当前节点编码',
  `current_node_name` varchar(100) DEFAULT NULL COMMENT '当前节点名称',
  `current_assignee_user_id` bigint DEFAULT NULL COMMENT '当前处理人ID（与业务表的 assignee 同源）',
  `current_assignee_name` varchar(64) DEFAULT NULL COMMENT '当前处理人姓名快照',
  `flow_status` varchar(20) DEFAULT NULL COMMENT '流程状态（与 flow_instance.flow_status 同口径）',
  `started_by_user_id` bigint DEFAULT NULL COMMENT '发起人ID',
  `started_by_name` varchar(64) DEFAULT NULL COMMENT '发起人姓名快照',
  `started_at` datetime DEFAULT NULL COMMENT '发起时间',
  `finished_at` datetime DEFAULT NULL COMMENT '结束时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_wf_biz` (`biz_type`,`biz_id`) COMMENT '一张单据只绑一条流程实例',
  KEY `idx_wf_instance` (`instance_id`) COMMENT '从流程实例反查业务单据',
  KEY `idx_wf_assignee` (`current_assignee_user_id`,`flow_status`) COMMENT '我的待办（按处理人）',
  KEY `idx_wf_company` (`company_uscc`,`flow_status`,`started_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='业务单据与工作流实例绑定（单据↔流程的唯一索引）';

