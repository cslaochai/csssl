-- 表：ssl_cert_template
-- 内容：内置证书模板（公司通信/医生签名/二级CA）
-- 行数：3    幂等：先清空本表再插入，可重复执行
SET NAMES utf8mb4;

TRUNCATE TABLE `ssl_cert_template`;

INSERT INTO `ssl_cert_template` (`id`, `template_code`, `template_name`, `cert_type`, `algorithm`, `validity_days`, `key_usage`, `ext_key_usage`, `policy_oid`, `builtin`, `description`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`, `company_uscc`) VALUES (2117495840984547329, 'SERVER_COMM', '公司通信证书', 'SERVER', 'SM2', 730, 'digitalSignature,keyEncipherment', 'serverAuth', '1.2.156.112562.2.2.15', 1, '医保前置/局端等系统间加密传输通信证书（SM2 签名证书策略）', NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-03 13:55:24', NULL);
INSERT INTO `ssl_cert_template` (`id`, `template_code`, `template_name`, `cert_type`, `algorithm`, `validity_days`, `key_usage`, `ext_key_usage`, `policy_oid`, `builtin`, `description`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`, `company_uscc`) VALUES (2117495840984547330, 'DOCTOR_SIGN', '医生签名证书', 'CLIENT', 'SM2', 365, 'digitalSignature', 'clientAuth', '1.2.156.112562.2.2.15', 1, '医护电子签名证书（病历/处方签名，私钥申请方自持）', NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-03 13:55:24', NULL);
INSERT INTO `ssl_cert_template` (`id`, `template_code`, `template_name`, `cert_type`, `algorithm`, `validity_days`, `key_usage`, `ext_key_usage`, `policy_oid`, `builtin`, `description`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`, `company_uscc`) VALUES (2117495840984547331, 'SUB_CA', '二级CA签发证书', 'SUB_CA', 'RSA2048', 730, 'keyCertSign,cRLSign', NULL, NULL, 1, '二级CA证书（与根CA体系一致，支持轮换）', NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-03 13:55:24', NULL);
