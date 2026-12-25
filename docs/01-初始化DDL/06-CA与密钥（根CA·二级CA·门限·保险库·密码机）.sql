-- ============================================================
-- csssl 初始化 DDL · CA、门限份额与密钥保险库
-- 由当前 dev 库 ssl_ca 实际表结构反向生成于 2026-12-25。
-- 当前后端实体与该结构对齐；无外键，空库按模块顺序执行。
-- ============================================================
SET NAMES utf8mb4;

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
