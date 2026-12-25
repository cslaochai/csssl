-- 由当前 dev 库 ssl_ca 数据同步生成于 2026-12-25：ssl_cert_template
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS=0;
TRUNCATE TABLE `ssl_cert_template`;

INSERT INTO `ssl_cert_template` (`id`,`template_code`,`template_name`,`cert_type`,`cert_usage`,`algorithm`,`validity_days`,`key_usage`,`ext_key_usage`,`policy_oid`,`ca_system_name`,`builtin`,`description`,`created_by_user_id`,`created_by_name`,`created_at`,`updated_by_user_id`,`updated_by_name`,`updated_at`,`company_uscc`) VALUES ('2117495840984547329','SERVER_COMM','服务端通信证书','SERVER','SERVER_TLS','SM2','730','digitalSignature,keyAgreement','serverAuth','1.2.156.112562.2.2.16',NULL,'1','系统间服务端通信证书（前置机/局端/HIS 对接），SM2 密钥协商，用于 TLS 与系统间认证',NULL,'系统','2026-11-03 13:55:24',NULL,'系统','2026-12-15 13:28:34',NULL),('2117495840984547330','DOCTOR_SIGN','医生签名证书','CLIENT','PERSON_SIGN','SM2','365','digitalSignature,nonRepudiation','clientAuth,documentSigning','1.2.156.112562.2.2.15',NULL,'1','医护电子签名证书（病历/处方签名，私钥申请方自持）',NULL,'系统','2026-11-03 13:55:24',NULL,'系统','2026-12-13 22:40:29',NULL),('2117495840984547331','SUB_CA','二级CA签发证书','SUB_CA',NULL,'SM2','730','keyCertSign,cRLSign',NULL,NULL,NULL,'1','二级CA证书（与根CA体系一致，支持轮换）',NULL,'系统','2026-11-03 13:55:24',NULL,'系统','2026-12-15 13:28:34',NULL);

SET FOREIGN_KEY_CHECKS=1;