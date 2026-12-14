-- ============================================================
-- csssl 全量建表脚本（75 张表）
-- 由 docs/01-初始化DDL/NN-模块（细分）.sql 合并生成于 2026-12-14 —— 本文件是产物，勿直接改；改结构请改源文件后重跑
-- source/ssl_backend/db/build-from-docs.sh
-- ============================================================
-- 用法：空库执行一遍即可；已存在表的库不会被覆盖，改结构请走 ALTER 或 reset 重建。
-- 口径：无外键、无 DROP、无数据；文件内按「主表 → 明细表」排列。

SET NAMES utf8mb4;


-- ########## 01-系统基础（用户·角色·权限·菜单·参数·字典·附件） ##########

-- 领域：01-系统基础（用户·角色·权限·菜单·参数·字典·附件）
-- 库：ssl_ca    表数：10（现有 3 + 补齐 7）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_sys_user  CA认证中心管理用户
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA认证中心管理用户';

-- ----------------------------
-- ssl_sys_role  管理角色档案（预置角色不可删，自定义角色可增删）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='管理角色档案（预置角色不可删，自定义角色可增删）';

-- ----------------------------
-- ssl_role_perm  角色-权限点授权（保存/读取双向与法定上限取交集）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='角色-权限点授权（保存/读取双向与法定上限取交集）';

-- ----------------------------
-- ssl_sys_menu  菜单与权限点台账（菜单树 = 权限点的唯一权威，前端不再手写 router 权限字符串）
-- ----------------------------
CREATE TABLE `ssl_sys_menu` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `menu_code` varchar(64) NOT NULL COMMENT '菜单编码（全局唯一，如 certs/applications/companies）',
  `menu_name` varchar(64) NOT NULL COMMENT '菜单名称',
  `parent_code` varchar(64) DEFAULT NULL COMMENT '上级菜单编码（顶级为空）',
  `menu_type` tinyint NOT NULL DEFAULT '2' COMMENT '类型：1-目录 2-菜单 3-操作按钮',
  `route_path` varchar(200) DEFAULT NULL COMMENT '前端路由路径（按钮类为空）',
  `component` varchar(200) DEFAULT NULL COMMENT '前端组件路径',
  `icon` varchar(64) DEFAULT NULL COMMENT '图标名',
  `perm_code` varchar(64) DEFAULT NULL COMMENT '绑定权限点（menu:xxx / cert:issue 等，与 ssl_role_perm.perm_code 同源）',
  `sort_order` int NOT NULL DEFAULT '0' COMMENT '排序号（同级升序）',
  `visible` tinyint NOT NULL DEFAULT '1' COMMENT '1-显示 0-隐藏（隐藏仍参与授权判断）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `builtin` tinyint NOT NULL DEFAULT '0' COMMENT '1-内置（不可删） 0-自定义',
  `remark` varchar(200) DEFAULT NULL COMMENT '备注',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_menu_code` (`menu_code`),
  KEY `idx_menu_parent` (`parent_code`,`sort_order`) COMMENT '按父级渲染菜单树，同级按排序号取',
  KEY `idx_menu_perm` (`perm_code`) COMMENT '按权限点反查菜单（角色授权页勾选树）'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='菜单与权限点台账（菜单树与权限点同源，避免前后端两套口径）';

-- ----------------------------
-- ssl_sys_config  系统参数（运行期可调开关，禁止写死在代码里）
-- ----------------------------
CREATE TABLE `ssl_sys_config` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `config_key` varchar(100) NOT NULL COMMENT '参数键（点分命名：ca.crl.next-update-hours）',
  `config_name` varchar(100) NOT NULL COMMENT '参数名称（展示用）',
  `config_value` varchar(1000) DEFAULT NULL COMMENT '参数值（统一按字符串存，类型见 value_type）',
  `value_type` varchar(16) NOT NULL DEFAULT 'STRING' COMMENT '值类型：STRING/NUMBER/BOOLEAN/JSON',
  `config_group` varchar(32) NOT NULL DEFAULT 'COMMON' COMMENT '分组：CA/CRL/OCSP/TSA/RA/API/SECURITY/COMMON',
  `editable` tinyint NOT NULL DEFAULT '1' COMMENT '1-页面可改 0-只读（改需发版）',
  `builtin` tinyint NOT NULL DEFAULT '0' COMMENT '1-内置参数（不可删）',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（系统播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_config_key` (`config_key`),
  KEY `idx_config_group` (`config_group`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='系统参数（运行期开关，按分组维护）';

-- ----------------------------
-- ssl_sys_dict_type  字典类型（吊销原因码、机构类型、证书类型等统一走字典，不再散在代码枚举）
-- ----------------------------
CREATE TABLE `ssl_sys_dict_type` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `dict_code` varchar(64) NOT NULL COMMENT '字典编码（如 revoke_reason / cert_type / org_type）',
  `dict_name` varchar(64) NOT NULL COMMENT '字典名称',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `builtin` tinyint NOT NULL DEFAULT '0' COMMENT '1-内置（不可删）',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_dict_code` (`dict_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='字典类型';

-- ----------------------------
-- ssl_sys_dict_item  字典项
-- ----------------------------
CREATE TABLE `ssl_sys_dict_item` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `dict_code` varchar(64) NOT NULL COMMENT '字典编码（ssl_sys_dict_type.dict_code）',
  `item_value` varchar(64) NOT NULL COMMENT '字典值（存库值，如 RFC5280 吊销原因码 0~10）',
  `item_label` varchar(100) NOT NULL COMMENT '字典标签（展示值）',
  `sort_order` int NOT NULL DEFAULT '0' COMMENT '排序号',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `ext_json` varchar(500) DEFAULT NULL COMMENT '扩展属性 JSON（颜色/图标/是否终止状态等）',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_dict_item` (`dict_code`,`item_value`),
  KEY `idx_dict_item_sort` (`dict_code`,`sort_order`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='字典项';

-- ----------------------------
-- ssl_sys_attachment  附件（申请材料、审批回执统一走这一张，业务表只存附件ID）
-- ----------------------------
CREATE TABLE `ssl_sys_attachment` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（统一社会信用代码）',
  `biz_type` varchar(32) NOT NULL COMMENT '业务类型：CERT_APPLICATION/CERT_OP/COMPANY_OP/SUBCA_REBUILD/AUDIT_EXPORT',
  `biz_id` bigint DEFAULT NULL COMMENT '关联业务ID（未挂单时为空，提交时回填）',
  `biz_no` varchar(64) DEFAULT NULL COMMENT '关联业务单号（冗余检索用）',
  `file_name` varchar(256) NOT NULL COMMENT '原始文件名',
  `file_ext` varchar(16) DEFAULT NULL COMMENT '扩展名（pdf/jpg/png）',
  `mime_type` varchar(128) DEFAULT NULL COMMENT 'MIME 类型',
  `file_size` bigint DEFAULT NULL COMMENT '文件大小（字节）',
  `file_md5` varchar(32) DEFAULT NULL COMMENT '文件 MD5（秒传/去重）',
  `storage_path` varchar(512) NOT NULL COMMENT '存储路径（相对 store-dir）',
  `sensitive` tinyint NOT NULL DEFAULT '0' COMMENT '1-敏感件（身份证/授权书，下载需二次校验并留痕）',
  `uploader_user_id` bigint DEFAULT NULL COMMENT '上传人ID（ssl_sys_user.id）',
  `uploader_name` varchar(64) DEFAULT NULL COMMENT '上传人真实姓名（写入时快照）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-有效 0-已作废',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '上传时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_attach_biz` (`biz_type`,`biz_id`) COMMENT '按单据捞附件（详情页附件区一次取全）',
  KEY `idx_attach_md5` (`file_md5`) COMMENT '重复上传秒传',
  KEY `idx_attach_company` (`company_uscc`,`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='附件（统一存储，业务表单挂 biz_type+biz_id）';

-- ----------------------------
-- ssl_user_session  登录会话（JWT 会话台账，支撑强制下线/单点互斥/在线巡检）
-- ----------------------------
CREATE TABLE `ssl_user_session` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `user_id` bigint NOT NULL COMMENT '用户ID（ssl_sys_user.id）',
  `real_name` varchar(64) DEFAULT NULL COMMENT '用户姓名快照',
  `jti` varchar(64) NOT NULL COMMENT 'JWT 唯一标识（会话吊销按 jti 拉黑）',
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '登录时选定的公司域（NULL=平台级）',
  `login_ip` varchar(64) DEFAULT NULL COMMENT '登录IP',
  `login_location` varchar(64) DEFAULT NULL COMMENT '登录地（IP 解析归属地，用于异地登录风控）',
  `user_agent` varchar(300) DEFAULT NULL COMMENT '浏览器 UA',
  `token_version` int NOT NULL DEFAULT '0' COMMENT '签发时会话版本号（改密/改角色即失效）',
  `login_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '登录时间',
  `last_active_at` datetime DEFAULT NULL COMMENT '最近活动时间',
  `expire_at` datetime NOT NULL COMMENT '会话过期时间',
  `logout_at` datetime DEFAULT NULL COMMENT '退出时间（NULL=在线）',
  `logout_type` tinyint DEFAULT NULL COMMENT '退出方式：1主动 2超时 3强制下线 4改密失效',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-在线 0-已下线',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_session_jti` (`jti`),
  KEY `idx_session_user` (`user_id`,`status`) COMMENT '在线会话列表/强制下线',
  KEY `idx_session_expire` (`expire_at`) COMMENT '过期会话清理'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='登录会话台账（JWT jti 维度，支撑强制下线与在线巡检；流水表不挂通用审计列）';

-- ----------------------------
-- ssl_user_login_log  登录日志（成功/失败都记，连续失败与异地登录喂风控）
-- ----------------------------
CREATE TABLE `ssl_user_login_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `user_id` bigint DEFAULT NULL COMMENT '用户ID（账号不存在时为空）',
  `real_name` varchar(64) DEFAULT NULL COMMENT '姓名快照（账号不存在为空）',
  `login_account_masked` varchar(64) DEFAULT NULL COMMENT '登录账号掩码（只留首尾，账号本体只在 ssl_sys_user）',
  `login_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-口令 2-刷新令牌 3-单点',
  `result` tinyint NOT NULL DEFAULT '1' COMMENT '1-成功 0-失败',
  `fail_reason` varchar(200) DEFAULT NULL COMMENT '失败原因（口令错/锁定/停用/角色停用）',
  `login_ip` varchar(64) DEFAULT NULL COMMENT '登录IP',
  `login_location` varchar(64) DEFAULT NULL COMMENT '归属地',
  `user_agent` varchar(300) DEFAULT NULL COMMENT '浏览器 UA',
  `login_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '登录时间',
  PRIMARY KEY (`id`),
  KEY `idx_login_user_time` (`user_id`,`login_at`) COMMENT '按人拉登录轨迹（审计取证）',
  KEY `idx_login_time` (`login_at`) COMMENT '按时间巡检异常登录',
  KEY `idx_login_result` (`result`,`login_at`) COMMENT '失败次数统计（爆破探测）'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='登录日志（成功与失败均留痕；流水表不挂通用审计列）';


-- ########## 02-机构与接入（公司·系统·人员·客户端·变更单） ##########

-- 领域：02-机构与接入（公司·系统·人员·客户端·变更单）
-- 库：ssl_ca    表数：8（现有 5 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_ca_company  CA公司注册表（多根CA域隔离）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA公司注册表（多根CA域隔离）';

-- ----------------------------
-- ssl_ca_system  公司下的业务系统台账（证书归属单元；不再与二级CA一一绑定）
-- ----------------------------
CREATE TABLE `ssl_ca_system` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司（统一社会信用代码）',
  `system_name` varchar(128) NOT NULL COMMENT '系统名称（= 证书主体 O；公司内唯一，禁止路径分隔符）',
  `system_code` varchar(64) DEFAULT NULL COMMENT '系统编码（公司内唯一，如 HIS/PACS/YB_FRONT）',
  `system_type` varchar(16) NOT NULL DEFAULT 'OTHER' COMMENT '类型：HIS-院内业务 INSURANCE-医保平台 PREPOSITORY-前置机 SETTLEMENT-结算 DEVICE-设备 OTHER-其他',
  `allowed_usages` varchar(128) NOT NULL DEFAULT 'PERSON_SIGN,DEVICE_COMM,SERVER_TLS' COMMENT '允许的证书用途（逗号分隔）：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS',
  `deploy_mode` varchar(16) DEFAULT NULL COMMENT '部署方式：LOCAL-本地 CLOUD-云上',
  `deploy_location` varchar(128) DEFAULT NULL COMMENT '部署位置（机房/云区域）',
  `counterparty` varchar(128) DEFAULT NULL COMMENT '对接方（如国家医疗保障信息平台）',
  `external_issued` tinyint NOT NULL DEFAULT '0' COMMENT '证书是否由外部CA签发：1-外部签发（如医保前置机证书由国家医保统一PKI签发，本平台只登记台账与到期提醒，不得用本域SUB_CA签发） 0-本平台签发',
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司下的业务系统台账（证书归属单元；二级CA按公司域建一张，不随系统自动建）';

-- ----------------------------
-- ssl_api_client  外部系统 API 客户端（HIS 等；公司绑定+随机凭证）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='外部系统 API 客户端（HIS 等；公司绑定+随机凭证）';

-- ----------------------------
-- ssl_company_op_ticket  公司变更审批单（暂停/恢复/关闭/接入密钥重置双人复核；历史 CREATE 单可查）
-- ----------------------------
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
-- ssl_company_op_vote  公司变更单保管人投票（重新指派保管人原保管人投票）
-- ----------------------------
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

-- ----------------------------
-- ssl_employee  人员档案（证书主体的唯一来源：DN 里的 CN/OU 只从这里取，不从申请单自由文本拼）
-- ----------------------------
CREATE TABLE `ssl_employee` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司（统一社会信用代码）',
  `employee_no` varchar(64) NOT NULL COMMENT '工号（公司内唯一，证书主体 OU）',
  `real_name` varchar(64) NOT NULL COMMENT '姓名（证书主体 CN）',
  `dept_code` varchar(64) DEFAULT NULL COMMENT '科室编码（不进 DN，易变属性）',
  `dept_name` varchar(128) DEFAULT NULL COMMENT '科室名称（快照）',
  `post_name` varchar(64) DEFAULT NULL COMMENT '岗位/职务',
  `title_name` varchar(64) DEFAULT NULL COMMENT '职称',
  `id_card_type` varchar(16) DEFAULT NULL COMMENT '证件类型（居民身份证/护照）',
  `id_card_no_masked` varchar(64) DEFAULT NULL COMMENT '证件号掩码（仅展示后四位，明文不落库）',
  `phone` varchar(32) DEFAULT NULL COMMENT '手机号（展示做掩码）',
  `email` varchar(128) DEFAULT NULL COMMENT '邮箱（证书到期提醒用）',
  `sign_qualified` tinyint NOT NULL DEFAULT '0' COMMENT '1-具备电子签名资格（有在效签名证书且岗位达标） 0-无',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-在职 0-离职（离职即触发签名证书吊销）',
  `source` tinyint NOT NULL DEFAULT '1' COMMENT '来源：1-手工建 2-HIS 同步',
  `last_sync_at` datetime DEFAULT NULL COMMENT '最近同步时间（HIS 主数据为准）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id；同步写入为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（同步写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_emp_company_no` (`company_uscc`,`employee_no`) COMMENT '同一公司工号唯一，证书主体不重复建',
  KEY `idx_emp_name` (`company_uscc`,`real_name`) COMMENT '按姓名找人（发证查人）',
  KEY `idx_emp_status` (`company_uscc`,`status`) COMMENT '离职清理/吊销批处理',
  KEY `idx_emp_qualified` (`sign_qualified`,`status`) COMMENT '签名资格抽查'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='人员档案（证书主体权威来源，工号为 OU 锚点）';

-- ----------------------------
-- ssl_company_member  公司成员（账号在公司域里的角色绑定；同一个人可跨公司兼岗）
-- ----------------------------
CREATE TABLE `ssl_company_member` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '公司（统一社会信用代码）',
  `user_id` bigint NOT NULL COMMENT '用户ID（ssl_sys_user.id）',
  `real_name` varchar(64) DEFAULT NULL COMMENT '姓名快照',
  `member_role` varchar(32) NOT NULL COMMENT '公司内角色：COMPANY_ADMIN/COMPANY_APPROVER/OPERATOR/APPROVER/KEY_ADMIN/AUDITOR',
  `is_key_holder` tinyint NOT NULL DEFAULT '0' COMMENT '1-该公司根私钥份额保管人',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-在岗(可用) 0-已移除',
  `joined_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '加入时间',
  `left_at` datetime DEFAULT NULL COMMENT '移出时间',
  `remark` varchar(200) DEFAULT NULL COMMENT '备注',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_member_company_user` (`company_uscc`,`user_id`) COMMENT '一人在一公司只有一条成员记录',
  KEY `idx_member_user` (`user_id`,`status`) COMMENT '登录后取「我能进哪些公司域」',
  KEY `idx_member_role` (`company_uscc`,`member_role`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公司成员与公司内角色绑定';

-- ----------------------------
-- ssl_api_credential_history  接入凭证轮换历史（密钥本体不落库，只留版本与指纹）
-- ----------------------------
CREATE TABLE `ssl_api_credential_history` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `app_id` varchar(64) NOT NULL COMMENT '客户端标识（ssl_api_client.app_id）',
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司',
  `client_name` varchar(64) DEFAULT NULL COMMENT '客户端名称快照',
  `secret_version` int NOT NULL COMMENT '密钥版本号（轮换后 +1，旧版本立即失效）',
  `change_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-初次发放 2-主动轮换 3-疑似泄露重置 4-停用作废',
  `sign_type` varchar(16) DEFAULT NULL COMMENT '凭证形态：HMAC/SM2',
  `sign_key_fingerprint` varchar(128) DEFAULT NULL COMMENT '签名公钥指纹（SM2 场景，用于核对是否本人密钥）',
  `effective_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生效时间',
  `invalid_at` datetime DEFAULT NULL COMMENT '失效时间（NULL=当前有效）',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID（ssl_sys_user.id）',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照',
  `ticket_id` bigint DEFAULT NULL COMMENT '关联变更单ID（ssl_company_op_ticket，RESET_CREDENTIAL 单）',
  `remark` varchar(200) DEFAULT NULL COMMENT '变更说明',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '记录时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_cred_app_version` (`app_id`,`secret_version`),
  KEY `idx_cred_company` (`company_uscc`,`effective_at`),
  KEY `idx_cred_ticket` (`ticket_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='接入凭证轮换历史（只留版本与指纹，密钥明文永不落库；流水表不挂通用审计列）';


-- ########## 03-证书申请（RA受理·审核·指派·材料·批量） ##########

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


-- ########## 04-证书台账（证书·扩展·证书链·密钥·模板·策略） ##########

-- 领域：04-证书台账（证书·扩展·证书链·密钥·模板·策略）
-- 库：ssl_ca    表数：7（现有 2 + 补齐 5）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_ca_cert  CA证书总账（根CA+签发证书）
-- ----------------------------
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
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度(证书主体O快照);ROOT为NULL',
  `system_id` bigint DEFAULT NULL COMMENT '所属业务系统ID（ssl_ca_system.id；ROOT为NULL）',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT '证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS OTHER-其他',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_serial` (`serial_hex`),
  KEY `idx_type_status` (`cert_type`,`status`),
  KEY `idx_subject` (`subject_cn`),
  KEY `idx_valid_to` (`valid_to`),
  KEY `idx_company` (`company_uscc`,`status`),
  KEY `idx_company_serial` (`company_uscc`,`serial_hex`),
  KEY `idx_cert_system_usage` (`company_uscc`,`system_id`,`cert_usage`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA证书总账（根CA+签发证书）';

-- ----------------------------
-- ssl_cert_template  证书模板（GM/T 0034 §5.3.4）
-- ----------------------------
CREATE TABLE `ssl_cert_template` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `template_code` varchar(32) NOT NULL COMMENT '模板编码：SERVER_COMM-公司通信/DOCTOR_SIGN-医生签名/SUB_CA-二级CA',
  `template_name` varchar(64) NOT NULL COMMENT '模板名称',
  `cert_type` varchar(16) NOT NULL COMMENT '证书类型：SERVER/CLIENT/SUB_CA',
  `cert_usage` varchar(16) DEFAULT NULL COMMENT '证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS；SUB_CA为空',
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书模板（GM/T 0034 §5.3.4）';

-- ----------------------------
-- ssl_cert_extension  证书扩展明细（KeyUsage/EKU/SAN/CRLDP/AIA 逐条落库，验签与合规核查按行取证）
-- ----------------------------
CREATE TABLE `ssl_cert_extension` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `cert_id` bigint NOT NULL COMMENT '证书ID（ssl_ca_cert.id）',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `ext_oid` varchar(64) NOT NULL COMMENT '扩展 OID（2.5.29.17 / 1.3.6.1.5.5.7.1.1 等）',
  `ext_name` varchar(64) NOT NULL COMMENT '扩展名（SAN/KeyUsage/EKU/CRLDistributionPoints/AIA/PolicyOIDs）',
  `critical` tinyint NOT NULL DEFAULT '0' COMMENT '1-关键扩展',
  `ext_value` text COMMENT '扩展值（文本化，长扩展存结构化字符串）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_cert_ext` (`cert_id`,`ext_oid`) COMMENT '一张证书同一扩展只有一条',
  KEY `idx_ext_serial` (`serial_hex`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书扩展明细（按行取证扩展内容；不可变表不挂通用审计列）';

-- ----------------------------
-- ssl_cert_chain  证书链关系（根→二级CA→终端，链校验与"这张证书归谁签"的权威）
-- ----------------------------
CREATE TABLE `ssl_cert_chain` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `parent_cert_id` bigint DEFAULT NULL COMMENT '上级证书ID（根CA为空）',
  `parent_serial_hex` varchar(64) DEFAULT NULL COMMENT '上级证书序列号',
  `chain_level` tinyint NOT NULL COMMENT '层级：1-根CA 2-二级CA 3-终端证书',
  `chain_depth` tinyint NOT NULL DEFAULT '0' COMMENT '距根的深度（根=0）',
  `chain_path` varchar(500) DEFAULT NULL COMMENT '链路序列号串（根>二级>终端，便于整链一键取回）',
  `verified` tinyint NOT NULL DEFAULT '0' COMMENT '1-链校验通过',
  `verified_at` datetime DEFAULT NULL COMMENT '最近校验时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_chain_cert` (`cert_id`),
  KEY `idx_chain_parent` (`parent_cert_id`,`chain_level`) COMMENT '按上级取子树（重建链时递归）',
  KEY `idx_chain_company_level` (`company_uscc`,`chain_level`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书链关系（根-二级CA-终端三级）';

-- ----------------------------
-- ssl_cert_key  证书密钥档案（公钥指纹 + 私钥是否托管；私钥本体只在 ssl_key_vault）
-- ----------------------------
CREATE TABLE `ssl_cert_key` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `key_algorithm` varchar(32) NOT NULL COMMENT '密钥算法：SM2-256 / RSA-2048',
  `key_length` int DEFAULT NULL COMMENT '密钥长度（位）',
  `public_key_hex` varchar(2000) DEFAULT NULL COMMENT '公钥（SM2 为 04 前缀 130 hex）',
  `public_key_fingerprint` varchar(128) DEFAULT NULL COMMENT '公钥指纹（SHA-256），查重与"同钥多证"识别',
  `key_usage_mask` varchar(64) DEFAULT NULL COMMENT '密钥用途位（转文本，等价 KeyUsage）',
  `private_key_custody` tinyint NOT NULL DEFAULT '0' COMMENT '1-私钥由CA托管（存 ssl_key_vault） 0-申请方自持',
  `vault_id` bigint DEFAULT NULL COMMENT '私钥保险库条目ID（ssl_key_vault.id）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_cert_key_cert` (`cert_id`),
  KEY `idx_cert_key_fp` (`public_key_fingerprint`) COMMENT '同一公钥签发多张证书的排查（应告警）',
  KEY `idx_cert_key_vault` (`vault_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书密钥档案（公钥指纹与托管关系，私钥本体在保险库）';

-- ----------------------------
-- ssl_cert_policy  证书策略 OID 台账（GM/T 0015 策略声明，签发时写进证书策略扩展）
-- ----------------------------
CREATE TABLE `ssl_cert_policy` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `policy_oid` varchar(64) NOT NULL COMMENT '策略 OID（如 1.2.156.112562.2.2.15）',
  `policy_name` varchar(100) NOT NULL COMMENT '策略名称（通用证书策略/二级CA策略）',
  `cert_types` varchar(64) DEFAULT NULL COMMENT '适用证书类型（CSV：SERVER,CLIENT；同一 OID 可被多类模板共用）',
  `cps_uri` varchar(200) DEFAULT NULL COMMENT 'CPS 说明地址（证书策略扩展 qualifier）',
  `user_notice` varchar(500) DEFAULT NULL COMMENT '用户须知文本',
  `standard_ref` varchar(100) DEFAULT NULL COMMENT '依据标准（GM/T 0034-2014 等）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明（KeyUsage/EKU 由模板定义，策略只登记 OID 与 CPS）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（ssl_sys_user.id）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_policy_oid` (`policy_oid`),
  KEY `idx_policy_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书策略 OID 台账（策略与模板解耦，模板引用 OID）';

-- ----------------------------
-- ssl_cert_download_log  证书下载/导出记录（私钥与证书的每一次取用都要留痕）
-- ----------------------------
CREATE TABLE `ssl_cert_download_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `subject_cn` varchar(200) DEFAULT NULL COMMENT '主体CN快照',
  `download_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-证书PEM 2-证书DER 3-P7B链 4-私钥 5-整包(zip)',
  `include_private_key` tinyint NOT NULL DEFAULT '0' COMMENT '1-含私钥（高危，需单独权限点）',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照',
  `reason` varchar(200) DEFAULT NULL COMMENT '取用事由',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `downloaded_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '下载时间',
  PRIMARY KEY (`id`),
  KEY `idx_dl_cert` (`cert_id`,`downloaded_at`) COMMENT '证书详情页下载轨迹',
  KEY `idx_dl_company_time` (`company_uscc`,`downloaded_at`) COMMENT '公司域导出审计',
  KEY `idx_dl_private` (`include_private_key`,`downloaded_at`) COMMENT '私钥导出专项巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书下载与导出留痕（含私钥导出专项；流水表不挂通用审计列）';


-- ########## 05-证书生命周期（操作单·吊销·更新·到期） ##########

-- 领域：05-证书生命周期（操作单·吊销·更新·到期）
-- 库：ssl_ca    表数：4（现有 1 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_cert_op_ticket  证书操作审批单（吊销/挂起/更新/重签双人复核）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书操作审批单（吊销/挂起/更新/重签双人复核）';

-- ----------------------------
-- ssl_cert_revoke_record  吊销/挂起事实表（进 CRL 的唯一依据，一张证书可多次挂起-恢复）
-- ----------------------------
CREATE TABLE `ssl_cert_revoke_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（CRL 按系统发布，吊销必须带系统）',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `subject_cn` varchar(200) DEFAULT NULL COMMENT '主体CN快照',
  `action` varchar(16) NOT NULL COMMENT '动作：REVOKE-吊销 SUSPEND-挂起 UNSUSPEND-解除挂起',
  `reason_code` tinyint DEFAULT NULL COMMENT 'RFC 5280 吊销原因码 0-10（keyCompromise 等）',
  `reason_text` varchar(200) DEFAULT NULL COMMENT '原因说明（业务侧填写）',
  `effective_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '生效时间（写入 CRL 的 revocationDate）',
  `expect_unhold_at` datetime DEFAULT NULL COMMENT '预计解除挂起时间（挂起时填，到期提醒）',
  `ticket_id` bigint DEFAULT NULL COMMENT '来源操作单ID（ssl_cert_op_ticket.id）',
  `op_no` varchar(32) DEFAULT NULL COMMENT '操作单号快照',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID（系统自动吊销为 NULL）',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照（自动写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '记录时间',
  PRIMARY KEY (`id`),
  KEY `idx_rev_cert` (`cert_id`,`effective_at`) COMMENT '证书详情页生命周期时间线',
  KEY `idx_rev_company_time` (`company_uscc`,`effective_at`) COMMENT '按公司统计吊销量',
  KEY `idx_rev_serial` (`serial_hex`) COMMENT '序列号直查（OCSP/CRL 比对）',
  KEY `idx_rev_action` (`action`,`effective_at`) COMMENT '挂起未恢复的超期巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书吊销/挂起事实（CRL 条目来源；不可变流水表不挂通用审计列）';

-- ----------------------------
-- ssl_cert_renew_record  更新/重签溯源（新证换旧证必须能一路追回，不能只剩两条孤立证书）
-- ----------------------------
CREATE TABLE `ssl_cert_renew_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `renew_type` varchar(16) NOT NULL COMMENT 'RENEW-证书更新(同密钥) REKEY-密钥更新(换密钥) REISSUE-重签发(补办)',
  `old_cert_id` bigint NOT NULL COMMENT '旧证书ID',
  `old_serial_hex` varchar(64) NOT NULL COMMENT '旧序列号',
  `old_valid_to` datetime DEFAULT NULL COMMENT '旧证书到期时间',
  `new_cert_id` bigint DEFAULT NULL COMMENT '新证书ID（签发前为空）',
  `new_serial_hex` varchar(64) DEFAULT NULL COMMENT '新序列号',
  `new_valid_from` datetime DEFAULT NULL COMMENT '新证书生效时间',
  `new_valid_to` datetime DEFAULT NULL COMMENT '新证书到期时间',
  `ticket_id` bigint DEFAULT NULL COMMENT '来源操作单ID',
  `op_no` varchar(32) DEFAULT NULL COMMENT '操作单号快照',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照',
  `renewed_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '更新时间',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_renew_old` (`old_cert_id`),
  KEY `idx_renew_new` (`new_cert_id`),
  KEY `idx_renew_company_time` (`company_uscc`,`renewed_at`),
  KEY `idx_renew_serial` (`old_serial_hex`,`new_serial_hex`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书更新/重签溯源（旧证→新证）';

-- ----------------------------
-- ssl_cert_expire_task  到期提醒任务（30/15/7/1 天四档，续期闭环到人）
-- ----------------------------
CREATE TABLE `ssl_cert_expire_task` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL COMMENT '所属公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度',
  `cert_id` bigint NOT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `subject_cn` varchar(200) DEFAULT NULL COMMENT '主体CN快照',
  `valid_to` datetime NOT NULL COMMENT '到期时间（快照，重签后任务作废）',
  `remind_stage` tinyint NOT NULL COMMENT '提醒档位（天）：30/15/7/1',
  `remind_channel` varchar(16) NOT NULL DEFAULT 'SITE' COMMENT '渠道：SITE/SMS/MAIL',
  `sent_flag` tinyint NOT NULL DEFAULT '0' COMMENT '1-已发送',
  `sent_at` datetime DEFAULT NULL COMMENT '发送时间',
  `handler_user_id` bigint DEFAULT NULL COMMENT '接手人ID（谁在续期）',
  `handler_name` varchar(64) DEFAULT NULL COMMENT '接手人姓名快照',
  `handle_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待处理 1-已续期 2-确认停用 3-已忽略',
  `handle_remark` varchar(200) DEFAULT NULL COMMENT '处理说明',
  `handled_at` datetime DEFAULT NULL COMMENT '处理时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_expire_cert_stage` (`cert_id`,`remind_stage`) COMMENT '同一证书同一档位只提醒一次',
  KEY `idx_expire_due` (`sent_flag`,`valid_to`) COMMENT '到期扫描取待发任务',
  KEY `idx_expire_company` (`company_uscc`,`handle_status`) COMMENT '按公司看未闭环到期项'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='证书到期提醒任务（四档提醒 + 续期闭环）';


-- ########## 06-CA与密钥（根CA·二级CA·门限·保险库·密码机） ##########

-- 领域：06-CA与密钥（根CA·二级CA·门限·保险库·密码机）
-- 库：ssl_ca    表数：9（现有 4 + 补齐 5）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_ca_subca_ticket  二级CA重建申请单（3-of-5 保管人审批，批准后粘贴份额加载根私钥重建）
-- ----------------------------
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
-- ssl_ca_subca_approval  二级CA重建申请单逐人审批记录（5 名保管人各投一票）
-- ----------------------------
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
-- ssl_company_key_share  根私钥门限份额保管人绑定（5 份份额 × 5 名指定保管人）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='根私钥门限份额保管人绑定（5 份份额 × 5 名指定保管人）';

-- ----------------------------
-- ssl_key_vault  密钥保险库（私钥 SM4 密文落库，替代原 key.pem.enc 文件形态）
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密钥保险库（私钥 SM4 密文落库，替代原 key.pem.enc 文件形态）';

-- ----------------------------
-- ssl_ca_root  根CA与二级CA档案（CA 层级台账：一张证书是不是CA、谁签的、门限几选几）
-- ----------------------------
CREATE TABLE `ssl_ca_root` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（default=平台默认域）',
  `ca_level` tinyint NOT NULL COMMENT '层级：1-根CA 2-二级CA(SUB_CA)',
  `ca_name` varchar(64) NOT NULL COMMENT 'CA 名称（如 湘雅医院根CA / HIS接入二级CA）',
  `subject_dn` varchar(500) NOT NULL COMMENT '主体DN（RFC2253）',
  `cert_id` bigint NOT NULL COMMENT 'CA 证书ID（ssl_ca_cert.id）',
  `serial_hex` varchar(64) NOT NULL COMMENT 'CA 证书序列号',
  `algorithm` varchar(32) NOT NULL DEFAULT 'SM2' COMMENT '算法：SM2 / RSA2048',
  `key_length` int DEFAULT NULL COMMENT '密钥长度（位）',
  `fingerprint_sha256` varchar(128) DEFAULT NULL COMMENT '证书指纹（SHA-256），跨库比对用',
  `valid_from` datetime NOT NULL COMMENT '生效时间',
  `valid_to` datetime NOT NULL COMMENT '到期时间',
  `share_threshold` tinyint DEFAULT NULL COMMENT '私钥门限（3-of-5 的 3，仅根CA）',
  `share_total` tinyint DEFAULT NULL COMMENT '私钥份额总数（3-of-5 的 5，仅根CA）',
  `vault_id` bigint DEFAULT NULL COMMENT '私钥保险库条目ID（在线态）',
  `parent_ca_id` bigint DEFAULT NULL COMMENT '上级CA档案ID（二级CA指向根CA）',
  `status` varchar(16) NOT NULL DEFAULT 'ACTIVE' COMMENT 'ACTIVE-在用 RETIRED-已退役（停止签发） REVOKED-已吊销',
  `retired_at` datetime DEFAULT NULL COMMENT '退役时间',
  `remark` varchar(500) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID（建CA时写操作人，自动建为 NULL）',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（自动建写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID（ssl_sys_user.id）',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_ca_root_cert` (`cert_id`),
  KEY `idx_ca_root_company_level` (`company_uscc`,`ca_level`,`status`) COMMENT '按公司取当前在用根/二级CA',
  KEY `idx_ca_root_serial` (`serial_hex`),
  KEY `idx_ca_root_parent` (`parent_ca_id`) COMMENT '根下的二级CA列表'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA 层级档案（根CA / 二级CA，含门限参数与状态）';

-- ----------------------------
-- ssl_key_rotation  密钥轮换记录（TSA/审计签名/接入密钥都轮换，轮换必须可追溯）
-- ----------------------------
CREATE TABLE `ssl_key_rotation` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '所属公司（平台级密钥为 NULL）',
  `key_scope` varchar(16) NOT NULL COMMENT '密钥域：ROOT/SUB_CA/TSA/AUDIT_SIGN/API/ISSUED',
  `rotation_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-定期轮换 2-应急轮换(疑似泄露) 3-算法升级',
  `old_vault_id` bigint DEFAULT NULL COMMENT '旧密钥保险库条目ID',
  `old_fingerprint` varchar(128) DEFAULT NULL COMMENT '旧密钥/证书指纹',
  `new_vault_id` bigint DEFAULT NULL COMMENT '新密钥保险库条目ID',
  `new_fingerprint` varchar(128) DEFAULT NULL COMMENT '新密钥/证书指纹',
  `reason` varchar(500) DEFAULT NULL COMMENT '轮换事由',
  `impact_note` varchar(500) DEFAULT NULL COMMENT '影响说明（历史签名是否仍可验、需重签范围）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-待执行 RUNNING-执行中 DONE-已完成 FAILED-失败',
  `started_at` datetime DEFAULT NULL COMMENT '开始时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `operator_user_id` bigint DEFAULT NULL COMMENT '执行人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '执行人姓名快照（自动轮换写「系统」）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_rot_scope` (`key_scope`,`created_at`) COMMENT '按密钥域看轮换历史',
  KEY `idx_rot_company` (`company_uscc`,`key_scope`),
  KEY `idx_rot_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密钥轮换记录（旧指纹→新指纹，影响面留档）';

-- ----------------------------
-- ssl_key_access_log  私钥访问留痕（解封、读取、导出：门限签名的每一次动用都要有据）
-- ----------------------------
CREATE TABLE `ssl_key_access_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '所属公司（平台级为 NULL）',
  `vault_id` bigint DEFAULT NULL COMMENT '保险库条目ID',
  `key_scope` varchar(16) NOT NULL COMMENT '密钥域：ROOT/SUB_CA/TSA/AUDIT_SIGN/ISSUED',
  `action` varchar(16) NOT NULL COMMENT '动作：READ-读取解密 SEAL-封存 UNSEAL-解封 EXPORT-导出 ROTATE-轮换',
  `ticket_id` bigint DEFAULT NULL COMMENT '授权依据单据（SUBCA 重建单/变更单）',
  `reason` varchar(500) DEFAULT NULL COMMENT '动用事由',
  `share_provided` tinyint NOT NULL DEFAULT '0' COMMENT '1-本次为门限份额重组后解封',
  `share_count` tinyint DEFAULT NULL COMMENT '实际使用份额数',
  `result` tinyint NOT NULL DEFAULT '1' COMMENT '1-成功 0-失败',
  `fail_reason` varchar(200) DEFAULT NULL COMMENT '失败原因（份额不匹配/KEK 不一致）',
  `operator_user_id` bigint DEFAULT NULL COMMENT '操作人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '操作人姓名快照',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `accessed_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '访问时间',
  PRIMARY KEY (`id`),
  KEY `idx_keyacc_company_time` (`company_uscc`,`accessed_at`) COMMENT '按公司查私钥动用轨迹',
  KEY `idx_keyacc_vault` (`vault_id`,`accessed_at`),
  KEY `idx_keyacc_action` (`action`,`accessed_at`) COMMENT '解封/导出专项巡检'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='私钥访问审计流水（流水表不挂通用审计列）';

-- ----------------------------
-- ssl_crypto_device  密码机/加密服务（国密合规要求根私钥最终落密码机，软件模式仅开发用）
-- ----------------------------
CREATE TABLE `ssl_crypto_device` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT NULL COMMENT '所属公司（平台级为 NULL）',
  `device_code` varchar(64) NOT NULL COMMENT '设备编码',
  `device_name` varchar(100) NOT NULL COMMENT '设备名称',
  `device_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-软件密码模块 2-硬件密码机(HSM) 3-云KMS',
  `vendor` varchar(64) DEFAULT NULL COMMENT '厂商（江南天安/三未信安/阿里云KMS）',
  `model` varchar(64) DEFAULT NULL COMMENT '型号',
  `endpoint` varchar(200) DEFAULT NULL COMMENT '服务地址（IP:端口 或 KMS Endpoint）',
  `slot_no` int DEFAULT NULL COMMENT '密码机槽位/密钥索引',
  `algorithm_support` varchar(100) DEFAULT NULL COMMENT '支持算法（SM2/SM3/SM4/RSA）',
  `key_scope` varchar(16) DEFAULT NULL COMMENT '承载密钥域：ROOT/SUB_CA/TSA',
  `health_status` tinyint NOT NULL DEFAULT '1' COMMENT '1-正常 0-异常 2-未知',
  `last_check_at` datetime DEFAULT NULL COMMENT '最近健康检查时间',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `remark` varchar(500) DEFAULT NULL COMMENT '说明（证书、序列号、接入方式）',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_device_code` (`device_code`),
  KEY `idx_device_company` (`company_uscc`,`device_type`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='密码机/加密服务台账（软件与硬件两种承载）';

-- ----------------------------
-- ssl_share_handover  份额移交记录（保管人离职/调岗，份额换手必须有人签字留痕）
-- ----------------------------
CREATE TABLE `ssl_share_handover` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(18) NOT NULL COMMENT '公司（统一社会信用代码）',
  `share_index` int NOT NULL COMMENT '份额编号（1~5）',
  `from_holder_user_id` bigint DEFAULT NULL COMMENT '原保管人ID（首次绑定为空）',
  `from_holder_name` varchar(64) DEFAULT NULL COMMENT '原保管人姓名快照',
  `to_holder_user_id` bigint NOT NULL COMMENT '新保管人ID',
  `to_holder_name` varchar(64) DEFAULT NULL COMMENT '新保管人姓名快照',
  `handover_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-离职交接 2-调岗 3-重新指派保管人 4-保管人停用回收',
  `ticket_id` bigint DEFAULT NULL COMMENT '依据单据（REASSIGN_HOLDERS 变更单）',
  `vault_reencrypted` tinyint NOT NULL DEFAULT '0' COMMENT '1-份额已按新保管人重新加密落库',
  `handover_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '移交时间',
  `operator_user_id` bigint DEFAULT NULL COMMENT '经办人ID',
  `operator_name` varchar(64) DEFAULT NULL COMMENT '经办人姓名快照',
  `remark` varchar(500) DEFAULT NULL COMMENT '交接说明',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_handover_company` (`company_uscc`,`share_index`,`handover_at`) COMMENT '按公司看某一份份额的完整换手链',
  KEY `idx_handover_to` (`to_holder_user_id`),
  KEY `idx_handover_ticket` (`ticket_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='根私钥份额移交记录（流水表不挂通用审计列）';


-- ########## 07-吊销发布（CRL·OCSP） ##########

-- 领域：07-吊销发布（CRL·OCSP）
-- 库：ssl_ca    表数：4（现有 1 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_crl_state  CRL发布状态（多实例一致性，取代crl-state.json）
-- ----------------------------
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

-- ----------------------------
-- ssl_crl   CRL 发布历史（每发布一次留一份，编号单调递增，历史 CRL 不可改）
-- ----------------------------
CREATE TABLE `ssl_crl` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（每公司每系统独立 CRL）',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度（证书主体O）',
  `ca_cert_id` bigint DEFAULT NULL COMMENT '签发该 CRL 的 CA 证书ID',
  `crl_number` bigint NOT NULL COMMENT 'CRL 编号（单调递增）',
  `crl_type` varchar(16) NOT NULL DEFAULT 'FULL' COMMENT 'FULL-全量 DELTA-增量',
  `base_number` bigint DEFAULT NULL COMMENT '增量 CRL 指向的全量编号（FULL 为空）',
  `this_update` datetime(6) NOT NULL COMMENT '本期发布时间',
  `next_update` datetime(6) NOT NULL COMMENT '下期发布时间（CDP 客户端按此刷新）',
  `entry_count` int NOT NULL DEFAULT '0' COMMENT '条目数',
  `fingerprint` varchar(64) DEFAULT NULL COMMENT '内容指纹（吊销集合 SHA-256，判重与对账用）',
  `crl_pem` mediumtext NOT NULL COMMENT 'CRL DER/PEM 原文（对外发布用）',
  `publish_channel` varchar(16) NOT NULL DEFAULT 'HTTP' COMMENT '发布渠道：HTTP/FILE/LDAP',
  `published_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发布时间',
  `publisher_user_id` bigint DEFAULT NULL COMMENT '发布人ID（定时任务为 NULL）',
  `publisher_name` varchar(64) DEFAULT NULL COMMENT '发布人姓名快照（自动发布写「系统」）',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_crl_no` (`company_uscc`,`system_name`,`crl_type`,`crl_number`) COMMENT '同域同类型编号唯一',
  KEY `idx_crl_pub_time` (`published_at`) COMMENT '按发布时间取最新一份',
  KEY `idx_crl_company` (`company_uscc`,`system_name`,`this_update`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CRL 发布历史（每期一份，不可改；流水表不挂通用审计列）';

-- ----------------------------
-- ssl_crl_entry   CRL 条目（哪张证、什么原因、何时进 CRL：OCSP 与 CRL 共用同一份事实）
-- ----------------------------
CREATE TABLE `ssl_crl_entry` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `system_name` varchar(128) DEFAULT NULL COMMENT '系统维度',
  `crl_id` bigint NOT NULL COMMENT '所属 CRL 发布记录ID',
  `crl_number` bigint NOT NULL COMMENT 'CRL 编号',
  `cert_id` bigint DEFAULT NULL COMMENT '证书ID',
  `serial_hex` varchar(64) NOT NULL COMMENT '证书序列号',
  `reason_code` tinyint DEFAULT NULL COMMENT 'RFC 5280 吊销原因码',
  `revoked_at` datetime NOT NULL COMMENT '吊销时间（写入 CRL 的 revocationDate）',
  `revoke_record_id` bigint DEFAULT NULL COMMENT '吊销事实ID（ssl_cert_revoke_record.id）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '入库时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_crl_entry` (`crl_id`,`serial_hex`) COMMENT '同一份 CRL 里一条序列号只出现一次',
  KEY `idx_entry_serial` (`company_uscc`,`serial_hex`) COMMENT '按序列号查是否已吊销（OCSP 快路径）',
  KEY `idx_entry_cert` (`cert_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CRL 条目（CRL 与 OCSP 共用吊销事实；不可变表不挂通用审计列）';

-- ----------------------------
-- ssl_ocsp_request_log   OCSP 响应查询日志（业务系统每次验签都会打，按天统计与慢查询定位）
-- ----------------------------
CREATE TABLE `ssl_ocsp_request_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '请求方公司域（按 appId 反查，匿名为 default）',
  `app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId（对外接口通道）',
  `serial_hex` varchar(64) DEFAULT NULL COMMENT '被查询证书序列号',
  `request_type` tinyint NOT NULL DEFAULT '1' COMMENT '1-GET 2-POST',
  `cert_status` varchar(16) DEFAULT NULL COMMENT '响应结论：GOOD/REVOKED/UNKNOWN',
  `result_code` varchar(16) NOT NULL DEFAULT 'SUCCESSFUL' COMMENT 'OCSP 响应码：SUCCESSFUL/MALFORMED_REQUEST/INTERNAL_ERROR/TRY_LATER/UNAUTHORIZED',
  `response_ms` int DEFAULT NULL COMMENT '响应耗时（毫秒）',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '请求时间',
  PRIMARY KEY (`id`),
  KEY `idx_ocsp_serial` (`serial_hex`,`requested_at`) COMMENT '某张证书被查频率（泄露排查）',
  KEY `idx_ocsp_time` (`requested_at`) COMMENT '按小时聚合 QPS 与耗时',
  KEY `idx_ocsp_app` (`app_id`,`requested_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='OCSP 查询日志（高频流水表，按时间分区/定期归档；不挂通用审计列）';


-- ########## 08-时间戳（TSA） ##########

-- 领域：08-时间戳（TSA）
-- 库：ssl_ca    表数：3（现有 0 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_tsa_config   时间戳服务配置（一个域一套 TSA 策略：摘要算法、策略 OID、签名证书）
-- ----------------------------
CREATE TABLE `ssl_tsa_config` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司（default=平台默认 TSA 域）',
  `tsa_name` varchar(64) NOT NULL COMMENT 'TSA 名称（展示与令牌 tsa 字段）',
  `policy_oid` varchar(64) DEFAULT NULL COMMENT '时间戳策略 OID（RFC 3161 policy 字段）',
  `digest_algorithm` varchar(16) NOT NULL DEFAULT 'SM3' COMMENT '摘要算法：SM3/SHA-256',
  `cert_id` bigint DEFAULT NULL COMMENT 'TSA 签名证书ID（ssl_ca_cert.id）',
  `serial_hex` varchar(64) DEFAULT NULL COMMENT 'TSA 签名证书序列号',
  `vault_id` bigint DEFAULT NULL COMMENT 'TSA 私钥保险库条目ID（可再生的密钥，丢失即重建换公钥）',
  `clock_source` varchar(64) DEFAULT NULL COMMENT '授时源（NTP 地址；合规要求可信时间源）',
  `accuracy_seconds` int DEFAULT NULL COMMENT '时间精度声明（秒）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `effective_from` datetime DEFAULT NULL COMMENT '生效时间',
  `effective_to` datetime DEFAULT NULL COMMENT '失效时间（TSA 证书轮换时改）',
  `remark` varchar(500) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tsa_company` (`company_uscc`) COMMENT '一个公司域一套在效 TSA 配置',
  KEY `idx_tsa_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='时间戳（TSA）服务配置';

-- ----------------------------
-- ssl_tsa_token    时间戳令牌（签出的时间戳必须可回验，令牌原文存档到期）
-- ----------------------------
CREATE TABLE `ssl_tsa_token` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `token_no` varchar(64) NOT NULL COMMENT '令牌编号（内部流水号）',
  `data_hash` varchar(128) NOT NULL COMMENT '原文摘要（hex）',
  `digest_algorithm` varchar(16) NOT NULL DEFAULT 'SM3' COMMENT '摘要算法',
  `tsa_serial_number` varchar(64) DEFAULT NULL COMMENT '令牌内 serialNumber（RFC 3161）',
  `gen_time` datetime(6) NOT NULL COMMENT '令牌生成时间（可信时间）',
  `tsa_cert_id` bigint DEFAULT NULL COMMENT '签名 TSA 证书ID',
  `token_der_base64` longtext COMMENT '令牌 DER 的 Base64（回验与再下载用）',
  `verify_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-未验 1-验签通过 2-验签失败',
  `verified_at` datetime DEFAULT NULL COMMENT '最近验签时间',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '绑定业务：AUDIT_LOG/CERT_ISSUE/ELECTRONIC_SIGN',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '绑定业务ID',
  `request_app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId（对外通道）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '入库时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tsa_token_no` (`token_no`),
  KEY `idx_tsa_token_hash` (`data_hash`) COMMENT '按原文摘要找回时间戳（重复取戳去重）',
  KEY `idx_tsa_token_biz` (`biz_type`,`biz_id`),
  KEY `idx_tsa_token_gen` (`gen_time`) COMMENT '按时间归档到冷存储'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='时间戳令牌存档（不可变表不挂通用审计列）';

-- ----------------------------
-- ssl_tsa_request_log   时间戳请求日志（失败原因按错误码归类，别只留一行 500）
-- ----------------------------
CREATE TABLE `ssl_tsa_request_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) DEFAULT 'default' COMMENT '所属公司',
  `app_id` varchar(64) DEFAULT NULL COMMENT '调用方 appId',
  `data_hash` varchar(128) DEFAULT NULL COMMENT '原文摘要',
  `digest_algorithm` varchar(16) DEFAULT NULL COMMENT '摘要算法',
  `data_size` int DEFAULT NULL COMMENT '原文大小（字节）',
  `result` tinyint NOT NULL DEFAULT '1' COMMENT '1-成功 0-失败',
  `error_code` varchar(32) DEFAULT NULL COMMENT '失败码：BAD_ALG/DATA_TOO_LARGE/TIME_NOT_AVAILABLE/UNAUTHORIZED',
  `error_msg` varchar(300) DEFAULT NULL COMMENT '失败描述',
  `token_id` bigint DEFAULT NULL COMMENT '成功时对应的令牌ID',
  `response_ms` int DEFAULT NULL COMMENT '响应耗时（毫秒）',
  `client_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '请求时间',
  PRIMARY KEY (`id`),
  KEY `idx_tsareq_time` (`requested_at`) COMMENT '按时间统计成功率',
  KEY `idx_tsareq_result` (`result`,`error_code`) COMMENT '失败原因归类',
  KEY `idx_tsareq_app` (`app_id`,`requested_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='时间戳请求日志（高频流水，定期归档；不挂通用审计列）';


-- ########## 09-审计与合规（哈希链·检查点·风险） ##########

-- 领域：09-审计与合规（哈希链·检查点·风险）
-- 库：ssl_ca    表数：4（现有 1 + 补齐 3）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_audit_log  CA管理操作审计日志
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='CA管理操作审计日志';

-- ----------------------------
-- ssl_audit_checkpoint  审计哈希链检查点（按批封存链头，验签只验检查点+抽样，不用全表扫）
-- ----------------------------
CREATE TABLE `ssl_audit_checkpoint` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `batch_no` varchar(32) NOT NULL COMMENT '检查点批次号（CK+日期+序号）',
  `start_log_id` bigint NOT NULL COMMENT '本批起始审计记录ID',
  `end_log_id` bigint NOT NULL COMMENT '本批结束审计记录ID',
  `start_at` datetime(6) NOT NULL COMMENT '本批起始时间',
  `end_at` datetime(6) NOT NULL COMMENT '本批结束时间',
  `record_count` int NOT NULL DEFAULT '0' COMMENT '记录数',
  `head_sign` varchar(256) DEFAULT NULL COMMENT '链头签名（本批第一条 prev_sign）',
  `tail_sign` varchar(256) DEFAULT NULL COMMENT '链尾签名（本批最后一条 sign）',
  `chain_hash` varchar(128) DEFAULT NULL COMMENT '本批链哈希（SHA-256，跨批串联）',
  `archive_path` varchar(512) DEFAULT NULL COMMENT '归档文件路径（审计冷备）',
  `verify_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-未验 1-通过 2-断链(篡改嫌疑)',
  `verified_at` datetime DEFAULT NULL COMMENT '最近验签时间',
  `verifier_user_id` bigint DEFAULT NULL COMMENT '验签人ID（定时任务为 NULL）',
  `verifier_name` varchar(64) DEFAULT NULL COMMENT '验签人姓名快照',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_ck_batch_no` (`batch_no`),
  KEY `idx_ck_range` (`company_uscc`,`start_log_id`,`end_log_id`) COMMENT '按审计记录ID定位所属批次',
  KEY `idx_ck_time` (`end_at`) COMMENT '按时间取最近检查点'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='审计哈希链检查点（分批封存，支撑抽查式验签）';

-- ----------------------------
-- ssl_audit_export_task  审计导出任务（等保/监管检查要交材料，导出动作本身也要留痕）
-- ----------------------------
CREATE TABLE `ssl_audit_export_task` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `task_no` varchar(32) NOT NULL COMMENT '任务号（EX+时间戳+随机）',
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `query_condition` text COMMENT '查询条件快照（JSON：时间范围/操作类型/操作人）',
  `export_format` varchar(16) NOT NULL DEFAULT 'CSV' COMMENT '导出格式：CSV/XLSX/PDF',
  `record_count` int NOT NULL DEFAULT '0' COMMENT '导出条数',
  `file_path` varchar(512) DEFAULT NULL COMMENT '导出文件路径',
  `file_md5` varchar(32) DEFAULT NULL COMMENT '文件 MD5（交付存证）',
  `status` varchar(16) NOT NULL DEFAULT 'PENDING' COMMENT 'PENDING-排队 RUNNING-生成中 DONE-可下载 FAILED-失败 EXPIRED-已过期',
  `fail_reason` varchar(300) DEFAULT NULL COMMENT '失败原因',
  `requested_by_user_id` bigint DEFAULT NULL COMMENT '申请人ID',
  `requested_by_name` varchar(64) DEFAULT NULL COMMENT '申请人姓名快照',
  `requested_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '申请时间',
  `finished_at` datetime DEFAULT NULL COMMENT '完成时间',
  `expire_at` datetime DEFAULT NULL COMMENT '下载失效时间（默认 7 天）',
  `download_count` int NOT NULL DEFAULT '0' COMMENT '下载次数',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_audit_exp_no` (`task_no`),
  KEY `idx_audit_exp_status` (`status`,`requested_at`) COMMENT '取待生成任务',
  KEY `idx_audit_exp_company` (`company_uscc`,`requested_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='审计导出任务（材料交付与导出留痕）';

-- ----------------------------
-- ssl_risk_event   安全风险事件（连续爆破、异地登录、批量吊销、私钥异常动用：要有人认领处置）
-- ----------------------------
CREATE TABLE `ssl_risk_event` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `event_type` varchar(32) NOT NULL COMMENT '事件类型：LOGIN_BRUTE_FORCE-连续登录失败 OFFSHORE_LOGIN-异地登录 MASS_REVOKE-批量吊销 UNAUTHORIZED_OP-越权操作 KEY_ACCESS_ABNORMAL-私钥异常动用 ISSUE_ABNORMAL-异常签发',
  `risk_level` tinyint NOT NULL DEFAULT '2' COMMENT '风险等级：1-低 2-中 3-高',
  `title` varchar(200) NOT NULL COMMENT '事件标题（列表展示）',
  `detail` varchar(1000) DEFAULT NULL COMMENT '事件详情（命中规则与数据快照）',
  `subject_user_id` bigint DEFAULT NULL COMMENT '相关用户ID',
  `subject_name` varchar(64) DEFAULT NULL COMMENT '相关用户姓名快照',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '关联业务类型',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '关联业务ID',
  `source_ip` varchar(64) DEFAULT NULL COMMENT '来源IP',
  `rule_code` varchar(64) DEFAULT NULL COMMENT '命中规则编码（风控规则可配）',
  `status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待处置 1-处理中 2-已处置 3-已忽略',
  `handler_user_id` bigint DEFAULT NULL COMMENT '处置人ID',
  `handler_name` varchar(64) DEFAULT NULL COMMENT '处置人姓名快照',
  `handled_at` datetime DEFAULT NULL COMMENT '处置时间',
  `handle_remark` varchar(500) DEFAULT NULL COMMENT '处置说明',
  `occurred_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发生时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  KEY `idx_risk_status_level` (`status`,`risk_level`,`occurred_at`) COMMENT '待处置按等级倒序展示',
  KEY `idx_risk_type` (`event_type`,`occurred_at`) COMMENT '按类型统计（哪类风险在涨）',
  KEY `idx_risk_company` (`company_uscc`,`occurred_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='安全风险事件（风控命中与处置闭环）';


-- ########## 10-消息与通知（站内信·模板·发送） ##########

-- 领域：10-消息与通知（站内信·模板·发送）
-- 库：ssl_ca    表数：3（现有 1 + 补齐 2）
-- 说明：DDL 快照 —— 现有表取自 dev 库 SHOW CREATE TABLE（2026-12-10 导出，已去掉自增值），补齐表按业务补设；
--       无 DROP / 无数据 / 不含外键约束，建表语句彼此独立，按「主表 → 明细表」顺序排列。
-- 口径：① 6 个通用审计列（created_by_user_id / created_by_name / created_at / updated_by_user_id /
--       updated_by_name / updated_at）由 AuditMetaObjectHandler 自动填，业务代码不手工 set；
--       ② 人员一律 *_user_id + 真实姓名快照，登录账号只允许存在 ssl_sys_user；
--       ③ 公司域一律 company_uscc（default = 平台默认域）；④ 日志/流水类表不挂通用审计列（写入即事实，不再修改）。

-- ----------------------------
-- ssl_message  站内信/消息中心
-- ----------------------------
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='站内信/消息中心';

-- ----------------------------
-- ssl_notify_template  通知模板（站内信/短信/邮件的文案集中管理，不在代码里拼字符串）
-- ----------------------------
CREATE TABLE `ssl_notify_template` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `template_code` varchar(64) NOT NULL COMMENT '模板编码（APP_APPROVED / CERT_EXPIRE_30 / CERT_REVOKED）',
  `template_name` varchar(100) NOT NULL COMMENT '模板名称',
  `channel` varchar(16) NOT NULL DEFAULT 'SITE' COMMENT '渠道：SITE-站内信 SMS-短信 MAIL-邮件',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '业务类型：CERT_APPLICATION/CERT_OP/COMPANY_OP/CERT_EXPIRE/RISK',
  `title_tpl` varchar(200) DEFAULT NULL COMMENT '标题模板（${变量} 占位）',
  `content_tpl` varchar(2000) NOT NULL COMMENT '正文模板（${变量} 占位）',
  `variables` varchar(500) DEFAULT NULL COMMENT '可用变量清单（applyNo/subjectCn/validTo）',
  `status` tinyint NOT NULL DEFAULT '1' COMMENT '1-启用 0-停用',
  `builtin` tinyint NOT NULL DEFAULT '0' COMMENT '1-内置（不可删，可改文案）',
  `remark` varchar(200) DEFAULT NULL COMMENT '说明',
  `created_by_user_id` bigint DEFAULT NULL COMMENT '创建人ID',
  `created_by_name` varchar(64) DEFAULT NULL COMMENT '创建人真实姓名（播种写「系统」）',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_by_user_id` bigint DEFAULT NULL COMMENT '修改人ID',
  `updated_by_name` varchar(64) DEFAULT NULL COMMENT '修改人真实姓名',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '修改时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_notify_tpl_code` (`template_code`,`channel`) COMMENT '同一模板编码在不同渠道各有一条',
  KEY `idx_notify_tpl_biz` (`biz_type`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='通知模板（多渠道路由的文案源）';

-- ----------------------------
-- ssl_notify_send_log  通知发送记录（短信要计费、邮件会进垃圾箱：发没发出去必须有据）
-- ----------------------------
CREATE TABLE `ssl_notify_send_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `company_uscc` varchar(32) NOT NULL DEFAULT 'default' COMMENT '所属公司',
  `template_code` varchar(64) DEFAULT NULL COMMENT '模板编码',
  `channel` varchar(16) NOT NULL DEFAULT 'SITE' COMMENT '渠道：SITE/SMS/MAIL',
  `recipient_user_id` bigint DEFAULT NULL COMMENT '接收人ID（外部收件人可为空）',
  `recipient_name` varchar(64) DEFAULT NULL COMMENT '接收人姓名快照',
  `recipient_address_masked` varchar(128) DEFAULT NULL COMMENT '收件地址掩码（手机号 138****8888 / 邮箱首尾）',
  `biz_type` varchar(32) DEFAULT NULL COMMENT '业务类型',
  `biz_id` varchar(64) DEFAULT NULL COMMENT '业务ID',
  `title` varchar(200) DEFAULT NULL COMMENT '实际标题',
  `content` varchar(1000) DEFAULT NULL COMMENT '实际正文',
  `send_status` tinyint NOT NULL DEFAULT '0' COMMENT '0-待发 1-已发 2-失败',
  `retry_count` int NOT NULL DEFAULT '0' COMMENT '重试次数',
  `provider_msg_id` varchar(128) DEFAULT NULL COMMENT '通道回执ID（短信/邮件服务商）',
  `error_msg` varchar(300) DEFAULT NULL COMMENT '失败原因',
  `sent_at` datetime DEFAULT NULL COMMENT '发送时间',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_notify_status` (`send_status`,`created_at`) COMMENT '失败重投',
  KEY `idx_notify_recipient` (`recipient_user_id`,`created_at`) COMMENT '按人看通知轨迹',
  KEY `idx_notify_biz` (`biz_type`,`biz_id`) COMMENT '单据详情页的通知记录',
  KEY `idx_notify_company` (`company_uscc`,`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='通知发送记录（含通道回执；流水表不挂通用审计列）';


-- ########## 11-接口与外联（推送·调用·对账） ##########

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


-- ########## 12-工作流（定义·节点·实例·任务·待办） ##########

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


-- ########## 13-统计与运维（日报·定时任务·备份） ##########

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

