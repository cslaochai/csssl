-- 表：ssl_cert_template
-- 内容：内置证书模板（服务端通信 / 医生签名 / 二级CA）
-- 行数：3    幂等：先清空本表再插入，可重复执行
--
-- 口径：模板＝证书策略（对齐 AD CS Certificate Template / EJBCA Certificate Profile），
-- 差异必须落在证书扩展里（KeyUsage / EKU / 有效期 / 策略 OID），否则模板没有存在意义。
-- 主体与模板强绑定：CLIENT 模板只签人员，SERVER 模板只签设备/系统，SUB_CA 不走 RA。
SET NAMES utf8mb4;

TRUNCATE TABLE `ssl_cert_template`;

INSERT INTO `ssl_cert_template` (`id`, `template_code`, `template_name`, `cert_type`, `algorithm`, `validity_days`, `key_usage`, `ext_key_usage`, `policy_oid`, `cert_usage`, `builtin`, `description`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`, `company_uscc`) VALUES (2117495840984547329, 'SERVER_COMM', '服务端通信证书', 'SERVER', 'SM2', 730, 'digitalSignature,keyAgreement', 'serverAuth', '1.2.156.112562.2.2.16', 'SERVER_TLS', 1, '系统间服务端通信证书（前置机/局端/HIS 对接），SM2 密钥协商，用于 TLS 与系统间认证', NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-03 13:55:24', NULL);
INSERT INTO `ssl_cert_template` (`id`, `template_code`, `template_name`, `cert_type`, `algorithm`, `validity_days`, `key_usage`, `ext_key_usage`, `policy_oid`, `cert_usage`, `builtin`, `description`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`, `company_uscc`) VALUES (2117495840984547330, 'DOCTOR_SIGN', '医生签名证书', 'CLIENT', 'SM2', 365, 'digitalSignature,nonRepudiation', 'clientAuth,documentSigning', '1.2.156.112562.2.2.15', 'PERSON_SIGN', 1, '医护电子签名证书（病历/处方签名，不可否认，私钥申请方自持）', NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-03 13:55:24', NULL);
INSERT INTO `ssl_cert_template` (`id`, `template_code`, `template_name`, `cert_type`, `algorithm`, `validity_days`, `key_usage`, `ext_key_usage`, `policy_oid`, `cert_usage`, `builtin`, `description`, `created_by_user_id`, `created_by_name`, `created_at`, `updated_by_user_id`, `updated_by_name`, `updated_at`, `company_uscc`) VALUES (2117495840984547331, 'SUB_CA', '二级CA签发证书', 'SUB_CA', 'SM2', 730, 'keyCertSign,cRLSign', NULL, NULL, NULL, 1, '二级CA证书（与根CA体系一致，支持轮换）', NULL, '系统', '2026-11-03 13:55:24', NULL, '系统', '2026-11-03 13:55:24', NULL);