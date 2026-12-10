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

