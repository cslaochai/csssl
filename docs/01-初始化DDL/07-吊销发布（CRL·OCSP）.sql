-- ============================================================
-- csssl 初始化 DDL · 吊销发布状态
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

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
