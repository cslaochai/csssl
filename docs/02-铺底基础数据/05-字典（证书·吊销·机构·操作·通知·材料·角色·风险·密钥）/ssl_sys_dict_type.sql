-- 表：ssl_sys_dict_type
-- 内容：内置字典分类（证书/吊销/机构/操作/通知/材料/人员角色/风险/密钥用途）。这几类是前后端共用的枚举口径，禁止页面各写一份硬编码
-- 行数：10    幂等：先清空本表再插入，可重复执行
SET NAMES utf8mb4;

TRUNCATE TABLE `ssl_sys_dict_type`;

INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (1, 'cert_type', '证书类型', 1, 1, 'ssl_ca_cert.cert_type 取值域', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (2, 'revoke_reason', '吊销原因码', 1, 1, 'RFC 5280 CRLReason，写进 CRL 条目 reasonCode', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (3, 'org_type', '机构类型', 1, 1, 'ssl_ca_company.org_type 取值域', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (4, 'cert_op_type', '证书操作类型', 1, 1, '吊销/暂停/恢复/更新/换密钥五类操作单', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (5, 'company_op_type', '公司变更类型', 1, 1, '公司暂停/恢复/注销/重置凭证/重新指定保管人', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (6, 'notify_channel', '通知渠道', 1, 1, '站内信/短信/邮件，按渠道决定是否需要 ssl_notify_send_log', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (7, 'material_type', '申请材料类型', 1, 1, 'RA 申请单附件分类，决定审核要点', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (8, 'member_role', '公司人员角色', 1, 1, '公司维度的人员身份，与平台角色 ssl_sys_role 分属两层', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (9, 'risk_event_type', '风险事件类型', 1, 1, 'ssl_risk_event.event_type 取值域，驱动审计告警', '系统');
INSERT INTO `ssl_sys_dict_type` (`id`, `dict_code`, `dict_name`, `status`, `builtin`, `remark`, `created_by_name`) VALUES (10, 'key_scope', '密钥用途', 1, 1, 'ssl_key_vault 与 ssl_cert_key 的密钥归属分类，决定是否可导出', '系统');