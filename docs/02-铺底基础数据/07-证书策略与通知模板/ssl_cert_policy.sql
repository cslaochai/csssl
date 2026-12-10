-- 表：ssl_cert_policy
-- 内容：证书策略 OID 台账。内置模板已引用 1.2.156.112562.2.2.15（服务端与人员证书共用同一策略），策略表只登记 OID 与 CPS，KeyUsage/EKU 由模板各自定义
-- 行数：1    幂等：先清空本表再插入，可重复执行
SET NAMES utf8mb4;

TRUNCATE TABLE `ssl_cert_policy`;

INSERT INTO `ssl_cert_policy` (`id`, `policy_oid`, `policy_name`, `cert_types`, `cps_uri`, `user_notice`, `standard_ref`, `status`, `remark`, `created_by_name`) VALUES (1, '1.2.156.112562.2.2.15', '通用证书策略', 'SERVER,CLIENT', NULL, '证书仅限本单位业务系统身份认证与电子签名使用，私钥由持有方自行保管，不得转借', 'GM/T 0034-2014', 1, '与内置模板 SERVER_COMM / DOCTOR_SIGN 的 policy_oid 一致；新增策略须同步模板', '系统');