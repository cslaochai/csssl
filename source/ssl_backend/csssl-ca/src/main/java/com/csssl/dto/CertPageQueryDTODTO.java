package com.csssl.dto;

import com.csssl.common.PageParam;
import lombok.Data;
import lombok.EqualsAndHashCode;

/**
 * 证书分页查询（certType/status 精确、keyword 命中 CN/序列号、companyUscc 域过滤）。
 */
@Data
@EqualsAndHashCode(callSuper = true)
public class CertPageQueryDTODTO extends PageParam {

    /**
     * 证书类型精确过滤（SERVER/CLIENT/ROOT/SUB_CA）；留空=根CA+终端证书，不含二级CA（二级CA 由根CA 行入口查）
     */
    private String certType;

    /**
     * 证书状态精确过滤（VALID/REVOKED/FROZEN/EXPIRED）
     */
    private String status;

    /**
     * 关键字（命中 主体CN/序列号）
     */
    private String keyword;

    /**
     * 公司数据域过滤
     */
    private String companyUscc;

    /**
     * 到期筛选：只返回「有效且到期日落在 N 天内」的证书（N>0 生效，优先于 status）
     */
    private Integer expiringDays;

    /**
     * 只看叶子证书（CLIENT/SERVER）：终端证书视图用，排除根CA/二级CA
     */
    private Boolean leafOnly;

    /**
     * 业务系统过滤（ssl_ca_system.id）
     */
    private Long systemId;

    /**
     * 证书用途过滤（PERSON_SIGN/DEVICE_COMM/SERVER_TLS/OTHER）
     */
    private String certUsage;

    /**
     * 证书来源过滤：ISSUED-本院签发 IMPORTED-外部导入（外部 CA 签发、仅登记台账）
     */
    private String certSource;
}
