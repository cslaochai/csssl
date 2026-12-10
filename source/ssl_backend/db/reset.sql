-- ============================================================
-- csssl 彻底重置（连账号一起清）
-- 由 docs/01-初始化DDL 的表清单合并生成于 2026-12-10
-- 用法：mysql ... < db/reset.sql 然后重导 db/schema.sql + data/init-dml.sql + init-key-admins.sql
-- ⚠️ 会删掉全部账号与业务数据，执行前务必确认库名。
-- ============================================================
SET FOREIGN_KEY_CHECKS=0;

DROP TABLE IF EXISTS `ssl_sys_user`;
DROP TABLE IF EXISTS `ssl_sys_role`;
DROP TABLE IF EXISTS `ssl_role_perm`;
DROP TABLE IF EXISTS `ssl_sys_menu`;
DROP TABLE IF EXISTS `ssl_sys_config`;
DROP TABLE IF EXISTS `ssl_sys_dict_type`;
DROP TABLE IF EXISTS `ssl_sys_dict_item`;
DROP TABLE IF EXISTS `ssl_sys_attachment`;
DROP TABLE IF EXISTS `ssl_user_session`;
DROP TABLE IF EXISTS `ssl_user_login_log`;
DROP TABLE IF EXISTS `ssl_ca_company`;
DROP TABLE IF EXISTS `ssl_ca_system`;
DROP TABLE IF EXISTS `ssl_api_client`;
DROP TABLE IF EXISTS `ssl_company_op_ticket`;
DROP TABLE IF EXISTS `ssl_company_op_vote`;
DROP TABLE IF EXISTS `ssl_employee`;
DROP TABLE IF EXISTS `ssl_company_member`;
DROP TABLE IF EXISTS `ssl_api_credential_history`;
DROP TABLE IF EXISTS `ssl_cert_application`;
DROP TABLE IF EXISTS `ssl_application_trail`;
DROP TABLE IF EXISTS `ssl_application_attachment`;
DROP TABLE IF EXISTS `ssl_application_urge`;
DROP TABLE IF EXISTS `ssl_application_batch`;
DROP TABLE IF EXISTS `ssl_application_assign_log`;
DROP TABLE IF EXISTS `ssl_ca_cert`;
DROP TABLE IF EXISTS `ssl_cert_template`;
DROP TABLE IF EXISTS `ssl_cert_extension`;
DROP TABLE IF EXISTS `ssl_cert_chain`;
DROP TABLE IF EXISTS `ssl_cert_key`;
DROP TABLE IF EXISTS `ssl_cert_policy`;
DROP TABLE IF EXISTS `ssl_cert_download_log`;
DROP TABLE IF EXISTS `ssl_cert_op_ticket`;
DROP TABLE IF EXISTS `ssl_cert_revoke_record`;
DROP TABLE IF EXISTS `ssl_cert_renew_record`;
DROP TABLE IF EXISTS `ssl_cert_expire_task`;
DROP TABLE IF EXISTS `ssl_ca_subca_ticket`;
DROP TABLE IF EXISTS `ssl_ca_subca_approval`;
DROP TABLE IF EXISTS `ssl_company_key_share`;
DROP TABLE IF EXISTS `ssl_key_vault`;
DROP TABLE IF EXISTS `ssl_ca_root`;
DROP TABLE IF EXISTS `ssl_key_rotation`;
DROP TABLE IF EXISTS `ssl_key_access_log`;
DROP TABLE IF EXISTS `ssl_crypto_device`;
DROP TABLE IF EXISTS `ssl_share_handover`;
DROP TABLE IF EXISTS `ssl_crl_state`;
DROP TABLE IF EXISTS `ssl_crl`;
DROP TABLE IF EXISTS `ssl_crl_entry`;
DROP TABLE IF EXISTS `ssl_ocsp_request_log`;
DROP TABLE IF EXISTS `ssl_tsa_config`;
DROP TABLE IF EXISTS `ssl_tsa_token`;
DROP TABLE IF EXISTS `ssl_tsa_request_log`;
DROP TABLE IF EXISTS `ssl_audit_log`;
DROP TABLE IF EXISTS `ssl_audit_checkpoint`;
DROP TABLE IF EXISTS `ssl_audit_export_task`;
DROP TABLE IF EXISTS `ssl_risk_event`;
DROP TABLE IF EXISTS `ssl_message`;
DROP TABLE IF EXISTS `ssl_notify_template`;
DROP TABLE IF EXISTS `ssl_notify_send_log`;
DROP TABLE IF EXISTS `ssl_push_outbox`;
DROP TABLE IF EXISTS `ssl_push_subscription`;
DROP TABLE IF EXISTS `ssl_api_call_log`;
DROP TABLE IF EXISTS `ssl_api_reconcile_task`;
DROP TABLE IF EXISTS `ssl_api_reconcile_detail`;
DROP TABLE IF EXISTS `flow_definition`;
DROP TABLE IF EXISTS `flow_node`;
DROP TABLE IF EXISTS `flow_skip`;
DROP TABLE IF EXISTS `flow_instance`;
DROP TABLE IF EXISTS `flow_task`;
DROP TABLE IF EXISTS `flow_his_task`;
DROP TABLE IF EXISTS `flow_user`;
DROP TABLE IF EXISTS `ssl_workflow_biz`;
DROP TABLE IF EXISTS `ssl_stat_daily`;
DROP TABLE IF EXISTS `ssl_scheduled_job`;
DROP TABLE IF EXISTS `ssl_job_run_log`;
DROP TABLE IF EXISTS `ssl_backup_record`;

SET FOREIGN_KEY_CHECKS=1;
