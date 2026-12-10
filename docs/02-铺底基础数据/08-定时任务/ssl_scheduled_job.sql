-- 表：ssl_scheduled_job
-- 内容：内置定时任务台账（3 条）。cron 与代码默认值一致（可在 application.yml 用 csssl.*-cron 覆盖）；handler_ref 写的是真实实现位置，接调度页时按它反射/注册
-- 行数：3    幂等：先清空本表再插入，可重复执行
SET NAMES utf8mb4;

TRUNCATE TABLE `ssl_scheduled_job`;

INSERT INTO `ssl_scheduled_job` (`id`, `job_code`, `job_name`, `job_group`, `cron_expr`, `handler_ref`, `params_json`, `allow_concurrent`, `misfire_policy`, `status`, `remark`, `builtin`, `created_by_name`) VALUES (1, 'crl-daily-refresh', 'CRL 每日发布', 'CA', '0 0 3 * * ?', 'com.csssl.service.CrlService#dailyRefresh', NULL, 0, 'RUN_ONCE', 1, '对应 csssl.crl-refresh-cron；按公司逐条续签 CRL，单公司失败不影响其余，暂停/注销公司不进定时名单', 1, '系统');
INSERT INTO `ssl_scheduled_job` (`id`, `job_code`, `job_name`, `job_group`, `cron_expr`, `handler_ref`, `params_json`, `allow_concurrent`, `misfire_policy`, `status`, `remark`, `builtin`, `created_by_name`) VALUES (2, 'cert-expiry-scan', '证书到期扫描', 'CA', '0 0 9 * * ?', 'com.csssl.service.CertExpiryScanService#scan', NULL, 0, 'RUN_ONCE', 1, '对应 csssl.cert-expiry-cron；按 ca.cert.expire-remind-stages 档位发提醒，同档位天内去重', 1, '系统');
INSERT INTO `ssl_scheduled_job` (`id`, `job_code`, `job_name`, `job_group`, `cron_expr`, `handler_ref`, `params_json`, `allow_concurrent`, `misfire_policy`, `status`, `remark`, `builtin`, `created_by_name`) VALUES (3, 'subca-daily-precheck', '二级CA到期预检', 'CA', '0 30 3 * * ?', 'com.csssl.service.CaService#dailyPrecheck', NULL, 0, 'RUN_ONCE', 1, '对应 csssl.subca-precheck-cron；进入 renew-before-days 窗口且根私钥可用时轮换，根离线只告警', 1, '系统');