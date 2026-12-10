-- ============================================================
-- csssl 清业务数据（保留角色·权限·模板·流程·平台账号）
-- 由 docs/03-运维脚本/01-清库重建（dev）.sql 合并生成于 2026-12-10 —— 本文件是产物，勿直接改；改结构请改源文件后重跑
-- source/ssl_backend/db/build-from-docs.sh
-- ============================================================
-- 用法：mysql ... < db/reset-keep-users.sql；清完重启后端会自愈重建根CA + SUB_CA + 5 份份额。

-- ============================================================
-- csssl 清库重建（仅 dev）
--
-- 做什么：清空全部业务表，保留铺底种子（角色/权限/证书模板/流程定义/平台账号）。
-- 清完重启后端：DataInitializer 重建根CA + SUB_CA + 5 份门限份额；公司需手工新建。
-- 注意：① 清库前先备份库 + store-dir 下的 master.key（旧密文只认旧 KEK）；
--       ② 磁盘 store-dir 建议一并清空，残留旧根CA份额会让新公司拿到错份额；
--       ③ 只清业务数据、保留账号，用本脚本；连账号一起清，改用 DROP DATABASE 后重导 01-初始化DDL。
-- ============================================================
SET FOREIGN_KEY_CHECKS=0;

TRUNCATE TABLE `ssl_sys_menu`;
TRUNCATE TABLE `ssl_sys_config`;
TRUNCATE TABLE `ssl_sys_dict_type`;
TRUNCATE TABLE `ssl_sys_dict_item`;
TRUNCATE TABLE `ssl_sys_attachment`;
TRUNCATE TABLE `ssl_user_session`;
TRUNCATE TABLE `ssl_user_login_log`;
TRUNCATE TABLE `ssl_ca_company`;
TRUNCATE TABLE `ssl_ca_system`;
TRUNCATE TABLE `ssl_api_client`;
TRUNCATE TABLE `ssl_company_op_ticket`;
TRUNCATE TABLE `ssl_company_op_vote`;
TRUNCATE TABLE `ssl_employee`;
TRUNCATE TABLE `ssl_company_member`;
TRUNCATE TABLE `ssl_api_credential_history`;
TRUNCATE TABLE `ssl_cert_application`;
TRUNCATE TABLE `ssl_application_trail`;
TRUNCATE TABLE `ssl_application_attachment`;
TRUNCATE TABLE `ssl_application_urge`;
TRUNCATE TABLE `ssl_application_batch`;
TRUNCATE TABLE `ssl_application_assign_log`;
TRUNCATE TABLE `ssl_ca_cert`;
TRUNCATE TABLE `ssl_cert_extension`;
TRUNCATE TABLE `ssl_cert_chain`;
TRUNCATE TABLE `ssl_cert_key`;
TRUNCATE TABLE `ssl_cert_policy`;
TRUNCATE TABLE `ssl_cert_download_log`;
TRUNCATE TABLE `ssl_cert_op_ticket`;
TRUNCATE TABLE `ssl_cert_revoke_record`;
TRUNCATE TABLE `ssl_cert_renew_record`;
TRUNCATE TABLE `ssl_cert_expire_task`;
TRUNCATE TABLE `ssl_ca_subca_ticket`;
TRUNCATE TABLE `ssl_ca_subca_approval`;
TRUNCATE TABLE `ssl_company_key_share`;
TRUNCATE TABLE `ssl_key_vault`;
TRUNCATE TABLE `ssl_ca_root`;
TRUNCATE TABLE `ssl_key_rotation`;
TRUNCATE TABLE `ssl_key_access_log`;
TRUNCATE TABLE `ssl_crypto_device`;
TRUNCATE TABLE `ssl_share_handover`;
TRUNCATE TABLE `ssl_crl_state`;
TRUNCATE TABLE `ssl_crl`;
TRUNCATE TABLE `ssl_crl_entry`;
TRUNCATE TABLE `ssl_ocsp_request_log`;
TRUNCATE TABLE `ssl_tsa_config`;
TRUNCATE TABLE `ssl_tsa_token`;
TRUNCATE TABLE `ssl_tsa_request_log`;
TRUNCATE TABLE `ssl_audit_log`;
TRUNCATE TABLE `ssl_audit_checkpoint`;
TRUNCATE TABLE `ssl_audit_export_task`;
TRUNCATE TABLE `ssl_risk_event`;
TRUNCATE TABLE `ssl_message`;
TRUNCATE TABLE `ssl_notify_template`;
TRUNCATE TABLE `ssl_notify_send_log`;
TRUNCATE TABLE `ssl_push_outbox`;
TRUNCATE TABLE `ssl_push_subscription`;
TRUNCATE TABLE `ssl_api_call_log`;
TRUNCATE TABLE `ssl_api_reconcile_task`;
TRUNCATE TABLE `ssl_api_reconcile_detail`;
TRUNCATE TABLE `flow_instance`;
TRUNCATE TABLE `flow_task`;
TRUNCATE TABLE `flow_his_task`;
TRUNCATE TABLE `flow_user`;
TRUNCATE TABLE `ssl_workflow_biz`;
TRUNCATE TABLE `ssl_stat_daily`;
TRUNCATE TABLE `ssl_scheduled_job`;
TRUNCATE TABLE `ssl_job_run_log`;
TRUNCATE TABLE `ssl_backup_record`;

-- 只保留平台级系统账号（admin / keyman1~5），业务用户全清
DELETE FROM `ssl_sys_user` WHERE username NOT IN ('admin','keyman1','keyman2','keyman3','keyman4','keyman5');

SET FOREIGN_KEY_CHECKS=1;
