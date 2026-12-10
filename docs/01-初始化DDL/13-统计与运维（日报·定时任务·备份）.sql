-- 领域：13-统计与运维（日报·定时任务·备份）
-- 库：ssl_ca    表数：4（现有 0 + 补齐 4）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_stat_daily  经营日报（签发量/吊销量/在效量按日按公司按系统汇总，报表不再打业务表）
-- ----------------------------
CREATE TABLE `ssl_stat_daily` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `stat_date` date NOT NULL COMMENT '统计日期',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '公司域',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（汇总行按系统，NULL=公司合计）',
  `apply_count` int NOT NULL DEFAULT '0' COMMENT '当日申请单数',
  `approve_count` int NOT NULL DEFAULT '0' COMMENT '当日批准数',
  `reject_count` int NOT NULL DEFAULT '0' COMMENT '当日驳回数',
  `issue_count` int NOT NULL DEFAULT '0' COMMENT '当日签发数',
  `revoke_count` int NOT NULL DEFAULT '0' COMMENT '当日吊销数',
  `suspend_count` int NOT NULL DEFAULT '0' COMMENT '当日挂起数',
  `renew_count` int NOT NULL DEFAULT '0' COMMENT '当日更新/重签数',
  `expire_count` int NOT NULL DEFAULT '0' COMMENT '当日过期数',
  `active_count` bigint NOT NULL DEFAULT '0' COMMENT '日终在效证书数',
  `avg_issue_minutes` int DEFAULT NULL COMMENT '平均签发时长（分钟，申请→签发）',
  `crl_number` bigint DEFAULT NULL COMMENT '日终 CRL 编号',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生成时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_stat_daily` (`stat_date`,`company_uscc`,`system_name`) COMMENT '同一天同维度只一行（重跑覆盖）',
  KEY `idx_stat_company_date` (`company_uscc`,`stat_date`) COMMENT '看板按公司取趋势'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='经营与签发日报（预聚合，报表不打业务表）';

-- ----------------------------
-- ssl_scheduled_job  定时任务（CRL 发布、到期扫描、对账、审计归档：统一编排与看门狗）
-- ----------------------------
CREATE TABLE `ssl_scheduled_job` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `job_code` varchar(64) NOT NULL COMMENT '任务编码（crlPublishJob / certExpireScanJob）',
  `job_name` varchar(100) NOT NULL COMMENT '任务名称',
  `job_group` varchar(32) NOT NULL DEFAULT 'DEFAULT' COMMENT '任务分组：CA/CRL/OCSP/TSA/RA/API/OPS',
  `cron_expr` varchar(64) NOT NULL COMMENT 'Cron 表达式',
  `handler_ref` varchar(128) NOT NULL COMMENT '实现引用（类#方法，如 com.csssl.service.CrlService#dailyRefresh；或 spring bean 名）',
  `params_json` varchar(1000) DEFAULT NULL COMMENT '任务参数 JSON',
  `allow_concurrent` tinyint NOT NULL DEFAULT '0' COMMENT '1-允许并发 0-单实例串行（多实例部署必需）',
  `misfire_policy` varchar(16) NOT NULL DEFAULT 'RUN_ONCE' COMMENT '错过触发策略：RUN_ONCE/SKIP',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `last_run_at` datetime DEFAULT NULL COMMENT '最近执行时间',
  `last_result` tinyint DEFAULT NULL COMMENT '最近结果：1-成功 0-失败',
  `last_cost_ms` int DEFAULT NULL COMMENT '最近耗时（毫秒）',
  `next_run_at` datetime DEFAULT NULL COMMENT '下次执行时间',
  `remark` varchar(300) DEFAULT NULL COMMENT '说明',
  `builtin` tinyint NOT NULL DEFAULT '1' COMMENT '1-内置任务（不可删）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_job_code` (`job_code`),
  KEY `idx_job_group` (`job_group`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='定时任务台账（含并发与补跑策略）';

-- ----------------------------
-- ssl_job_run_log  任务执行日志（失败要能回看哪一趟、跑了多久、处理多少条）
-- ----------------------------
CREATE TABLE `ssl_job_run_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `job_code` varchar(64) NOT NULL COMMENT '任务编码',
  `job_name` varchar(100) DEFAULT NULL COMMENT '任务名称快照',
  `trigger_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-定时触发 2-手工触发 3-补跑',
  `start_at` datetime NOT NULL COMMENT '开始时间',
  `end_at` datetime DEFAULT NULL COMMENT '结束时间',
  `cost_ms` int DEFAULT NULL COMMENT '耗时（毫秒）',
  `result` tinyint NOT NULL DEFAULT '1' COMMENT '1-成功 0-失败',
  `affect_count` int DEFAULT NULL COMMENT '处理条数（如发布了几张 CRL）',
  `error_msg` varchar(1000) DEFAULT NULL COMMENT '失败堆栈摘要',
  `operator_user_id` bigint DEFAULT NULL COMMENT '手工触发人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '手工触发人姓名快照',
  PRIMARY KEY (`id`),
  KEY `idx_jobrun_code` (`job_code`,`start_at`) COMMENT '按任务看执行历史',
  KEY `idx_jobrun_result` (`result`,`start_at`) COMMENT '失败任务巡检',
  KEY `idx_jobrun_time` (`start_at`) COMMENT '按时间清理历史'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='定时任务执行日志（流水表不挂通用审计列）';

-- ----------------------------
-- ssl_backup_record  备份记录（库 + 密钥目录 + 证书文件三件套，恢复演练结果一并留档）
-- ----------------------------
CREATE TABLE `ssl_backup_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `backup_no` varchar(32) NOT NULL COMMENT '备份编号（BK+日期+序号）',
  `backup_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-全量 2-增量 3-密钥目录(master.key/份额文件) 4-证书文件',
  `backup_scope` varchar(200) DEFAULT NULL COMMENT '备份范围（库名/目录路径）',
  `file_path` varchar(512) NOT NULL COMMENT '备份文件路径',
  `file_size` bigint DEFAULT NULL COMMENT '文件大小（字节）',
  `file_md5` varchar(32) DEFAULT NULL COMMENT '文件 MD5（完整性核对）',
  `storage_target` varchar(32) NOT NULL DEFAULT 'LOCAL' COMMENT '存放介质：LOCAL/NAS/OSS',
  `status` varchar(16) NOT NULL DEFAULT 'RUNNING' COMMENT 'RUNNING-进行中 DONE-完成 FAILED-失败',
  `fail_reason` varchar(300) DEFAULT NULL COMMENT '失败原因',
  `started_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '开始时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `restore_verified` tinyint NOT NULL DEFAULT '0' COMMENT '1-已做恢复演练并通过',
  `restore_verified_at` datetime DEFAULT NULL COMMENT '演练时间',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID（自动备份为 NULL）',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照（自动写「系统」）',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_backup_no` (`backup_no`),
  KEY `idx_backup_type_time` (`backup_type`,`started_at`) COMMENT '按类型看最近一次可用备份',
  KEY `idx_backup_status` (`status`),
  KEY `idx_backup_restore` (`restore_verified`,`started_at`) COMMENT '未演练备份的巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='备份与恢复演练记录（库/密钥/证书三类资产）';

