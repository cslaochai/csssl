-- 领域：11-接口与外联（推送·调用·对账）
-- 库：ssl_ca    表数：5（现有 1 + 补齐 4）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_push_outbox  对外推送投递箱
-- ----------------------------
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

-- ----------------------------
-- ssl_push_subscription  推送订阅（事件-地址-密钥 三元组可配，别把回调写死在配置里）
-- ----------------------------
CREATE TABLE `ssl_push_subscription` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `subscription_code` varchar(64) NOT NULL COMMENT '订阅编码',
  `subscription_name` varchar(100) NOT NULL COMMENT '订阅名称（如 HIS生产-申请单状态）',
  `event_type` varchar(32) NOT NULL COMMENT '订阅事件：APPLICATION_SUBMITTED/APPROVED/REJECTED/ISSUED/REVOKED/CERT_EXPIRING',
  `target_url` varchar(500) NOT NULL COMMENT '回调地址',
  `sign_key_id` varchar(64) DEFAULT NULL COMMENT '签名密钥标识（与 ssl_api_client.sign_public_key 对应）',
  `timeout_ms` int NOT NULL DEFAULT '5000' COMMENT '超时（毫秒）',
  `max_attempt` int NOT NULL DEFAULT '5' COMMENT '最大重试次数',
  `retry_policy` varchar(32) NOT NULL DEFAULT 'EXPONENTIAL' COMMENT '重试策略：FIXED/EXPONENTIAL',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `remark` varchar(300) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_push_sub_code` (`company_uscc`,`subscription_code`),
  KEY `idx_push_sub_event` (`event_type`,`status`) COMMENT '发事件时按事件类型取订阅方（一对多）'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='对外事件推送订阅（事件-地址-密钥）';

-- ----------------------------
-- ssl_api_call_log  对外接口调用日志（HIS 报"我调了"必须有据；验签失败要单独可见）
-- ----------------------------
CREATE TABLE `ssl_api_call_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '请求方公司域',
  `app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId',
  `client_name` varchar(64) DEFAULT NULL COMMENT '调用方名称快照',
  `api_path` varchar(200) NOT NULL COMMENT '接口路径（/ca/api/v1/certs/apply）',
  `http_method` varchar(8) NOT NULL DEFAULT 'POST' COMMENT 'HTTP 方法',
  `request_id` varchar(64) DEFAULT NULL COMMENT '请求唯一号（回执与调用方对账）',
  `biz_no` varchar(64) DEFAULT NULL COMMENT '业务单号（申请单号/操作单号）',
  `sign_type` varchar(16) DEFAULT NULL COMMENT '验签方式：SM2/HMAC/NONE',
  `sign_verified` tinyint DEFAULT NULL COMMENT '1-验签通过 0-验签失败 NULL-无需验签',
  `result_code` varchar(16) NOT NULL DEFAULT '0000' COMMENT '业务返回码（0000 成功）',
  `result_msg` varchar(300) DEFAULT NULL COMMENT '返回描述',
  `http_status` int DEFAULT NULL COMMENT 'HTTP 状态码',
  `cost_ms` int DEFAULT NULL COMMENT '耗时（毫秒）',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `request_size` int DEFAULT NULL COMMENT '请求体大小（字节）',
  `response_size` int DEFAULT NULL COMMENT '响应体大小（字节）',
  `called_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '调用时间',
  PRIMARY KEY (`id`),
  KEY `idx_apilog_app_time` (`app_id`,`called_at`) COMMENT '按接入方看调用量与错误率',
  KEY `idx_apilog_time` (`called_at`) COMMENT '全量按时间检索（问题复盘）',
  KEY `idx_apilog_biz` (`biz_no`) COMMENT '按单号串起一次业务的全链路',
  KEY `idx_apilog_sign` (`sign_verified`,`called_at`) COMMENT '验签失败专项巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='对外接口调用日志（高频流水，按时间归档；不挂通用审计列）';

-- ----------------------------
-- ssl_api_reconcile_task  对账批次（每日与 HIS 核对申请单与证书状态，差异必须落表）
-- ----------------------------
CREATE TABLE `ssl_api_reconcile_task` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `task_no` varchar(32) NOT NULL COMMENT '对账批次号（RC+日期+序号）',
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '对账公司域',
  `app_id` varchar(64) DEFAULT NULL COMMENT '对账接入方 appId',
  `biz_date` date NOT NULL COMMENT '业务日期',
  `total_count` int NOT NULL DEFAULT '0' COMMENT '核对总数',
  `match_count` int NOT NULL DEFAULT '0' COMMENT '一致条数',
  `diff_count` int NOT NULL DEFAULT '0' COMMENT '差异条数',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-待执行 RUNNING-对账中 DONE-已完成 FAILED-失败',
  `fail_reason` varchar(300) DEFAULT NULL COMMENT '失败原因',
  `requested_by_user_id` bigint DEFAULT NULL COMMENT '发起人ID（定时为 NULL）',
  `requested_by_name` varchar(64) DEFAULT NULL COMMENT '发起人姓名快照（定时写「系统」）',
  `started_at` datetime DEFAULT NULL COMMENT '开始时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_reconcile_task_no` (`task_no`),
  KEY `idx_reconcile_date` (`company_uscc`,`biz_date`) COMMENT '按公司按日取对账结果',
  KEY `idx_reconcile_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='对接对账批次';

-- ----------------------------
-- ssl_api_reconcile_detail  对账差异明细（缺单/多单/状态不一致逐条列，闭环到处理结果）
-- ----------------------------
CREATE TABLE `ssl_api_reconcile_detail` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `task_id` bigint NOT NULL COMMENT '对账批次ID',
  `task_no` varchar(32) DEFAULT NULL COMMENT '批次号快照',
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '公司域',
  `external_request_id` varchar(64) DEFAULT NULL COMMENT '外部请求唯一ID（对方口径）',
  `apply_no` varchar(64) DEFAULT NULL COMMENT '本地申请单号',
  `cert_serial_hex` varchar(64) DEFAULT NULL COMMENT '本地证书序列号',
  `diff_type` tinyint NOT NULL COMMENT '差异类型：1-我方缺失 2-对方多余 3-状态不一致 4-字段不一致',
  `diff_field` varchar(64) DEFAULT NULL COMMENT '不一致字段名（状态/主体/有效期）',
  `local_value` varchar(300) DEFAULT NULL COMMENT '本地值',
  `remote_value` varchar(300) DEFAULT NULL COMMENT '对端值',
  `handle_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待处理 1-已修正 2-确认无差异 3-已忽略',
  `handle_remark` varchar(300) DEFAULT NULL COMMENT '处理说明',
  `handler_user_id` bigint DEFAULT NULL COMMENT '处理人ID',
  `handler_name` varchar(64) DEFAULT NULL COMMENT '处理人姓名快照',
  `handled_at` datetime DEFAULT NULL COMMENT '处理时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_recdetail_task` (`task_id`,`diff_type`) COMMENT '批次详情按类型分组',
  KEY `idx_recdetail_status` (`handle_status`,`created_at`) COMMENT '未闭环差异跟踪'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='对接对账差异明细';

