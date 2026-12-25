-- ============================================================
-- csssl 清业务数据（保留角色·权限·模板·流程·平台账号）
-- 由 docs/03-运维脚本/01-清库重建（dev）.sql 合并生成于 2026-12-25 —— 本文件是产物，勿直接改；改结构请改源文件后重跑
-- source/ssl_backend/db/build-from-docs.sh
-- ============================================================
-- 用法：mysql ... < db/reset-keep-users.sql；清完重启后端会自愈重建根CA + SUB_CA + 5 份份额。

-- ============================================================
-- csssl 清业务数据（仅 dev）
--
-- 保留：
--   1. ssl_sys_role / ssl_role_perm：角色与权限点；
--   2. ssl_cert_template：内置证书模板；
--   3. flow_definition / flow_node / flow_skip：流程定义；
--   4. admin、keyman1~5 平台账号。
--
-- 清空：公司、系统、API 客户端、申请/审批/证书/操作单、CA 份额与密钥密文、
--       CRL 状态、审计、消息、投递箱和工作流运行时。
--
-- 注意：
--   ① 执行前备份数据库与 store-dir/master.key；
--   ② 若清空了 ssl_key_vault，通常还应同步清空磁盘 store-dir，避免旧根 CA
--      份额文件被“5 份齐全”判据误命中；需要磁盘清理时优先用 reset-dev-db.sh；
--   ③ 连账号和基础种子一起重建，使用 db/reset.sql + schema.sql + init-dml.sql
--      + init-key-admins.sql，或执行 reset-dev-db.sh。
-- ============================================================
SET FOREIGN_KEY_CHECKS=0;

TRUNCATE TABLE `ssl_ca_company`;
TRUNCATE TABLE `ssl_ca_system`;
TRUNCATE TABLE `ssl_api_client`;
TRUNCATE TABLE `ssl_company_op_ticket`;
TRUNCATE TABLE `ssl_company_op_vote`;

TRUNCATE TABLE `ssl_cert_application`;
TRUNCATE TABLE `ssl_application_trail`;

TRUNCATE TABLE `ssl_ca_cert`;
TRUNCATE TABLE `ssl_cert_op_ticket`;

TRUNCATE TABLE `ssl_company_key_share`;
TRUNCATE TABLE `ssl_ca_subca_ticket`;
TRUNCATE TABLE `ssl_ca_subca_approval`;
TRUNCATE TABLE `ssl_key_vault`;
TRUNCATE TABLE `ssl_crl_state`;

TRUNCATE TABLE `ssl_audit_log`;
TRUNCATE TABLE `ssl_message`;
TRUNCATE TABLE `ssl_push_outbox`;

TRUNCATE TABLE `flow_instance`;
TRUNCATE TABLE `flow_task`;
TRUNCATE TABLE `flow_his_task`;
TRUNCATE TABLE `flow_user`;

-- 只保留平台级系统账号（admin / keyman1~5），其余运行期账号清除。
DELETE FROM `ssl_sys_user`
WHERE `username` NOT IN ('admin', 'keyman1', 'keyman2', 'keyman3', 'keyman4', 'keyman5');

SET FOREIGN_KEY_CHECKS=1;
