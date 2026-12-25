-- ============================================================
-- csssl 初始化 DDL · 接口外联与投递箱
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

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
