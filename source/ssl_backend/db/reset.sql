-- ============================================================
-- csssl 彻底重置（连账号一起清）
-- 由 docs/01-初始化DDL 的表清单合并生成于 2026-12-25
-- 用法：mysql ... < db/reset.sql 然后重导 db/schema.sql + data/init-dml.sql + init-key-admins.sql
-- ⚠️ 会删掉全部账号与业务数据，执行前务必确认库名。
-- ============================================================
SET FOREIGN_KEY_CHECKS=0;

DROP TABLE IF EXISTS `ssl_sys_role`;
DROP TABLE IF EXISTS `ssl_role_perm`;
DROP TABLE IF EXISTS `ssl_sys_user`;
DROP TABLE IF EXISTS `ssl_ca_company`;
DROP TABLE IF EXISTS `ssl_ca_system`;
DROP TABLE IF EXISTS `ssl_api_client`;
DROP TABLE IF EXISTS `ssl_company_op_ticket`;
DROP TABLE IF EXISTS `ssl_company_op_vote`;
DROP TABLE IF EXISTS `ssl_cert_application`;
DROP TABLE IF EXISTS `ssl_application_trail`;
DROP TABLE IF EXISTS `ssl_cert_template`;
DROP TABLE IF EXISTS `ssl_ca_cert`;
DROP TABLE IF EXISTS `ssl_cert_op_ticket`;
DROP TABLE IF EXISTS `ssl_company_key_share`;
DROP TABLE IF EXISTS `ssl_ca_subca_ticket`;
DROP TABLE IF EXISTS `ssl_ca_subca_approval`;
DROP TABLE IF EXISTS `ssl_key_vault`;
DROP TABLE IF EXISTS `ssl_crl_state`;
DROP TABLE IF EXISTS `ssl_audit_log`;
DROP TABLE IF EXISTS `ssl_message`;
DROP TABLE IF EXISTS `ssl_push_outbox`;
DROP TABLE IF EXISTS `flow_definition`;
DROP TABLE IF EXISTS `flow_node`;
DROP TABLE IF EXISTS `flow_skip`;
DROP TABLE IF EXISTS `flow_instance`;
DROP TABLE IF EXISTS `flow_task`;
DROP TABLE IF EXISTS `flow_his_task`;
DROP TABLE IF EXISTS `flow_user`;

SET FOREIGN_KEY_CHECKS=1;
