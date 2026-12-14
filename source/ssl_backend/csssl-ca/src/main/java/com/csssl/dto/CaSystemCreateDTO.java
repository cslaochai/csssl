package com.csssl.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

/**
 * 新增业务系统请求（系统名与系统编码在公司内唯一）。
 */
@Data
public class CaSystemCreateDTO {

    @NotBlank(message = "必须指定所属公司")
    private String companyUscc;

    /**
     * 系统名称（= 证书主体 O；公司内唯一）
     */
    @NotBlank(message = "系统名称不能为空")
    private String systemName;

    /**
     * 系统编码（公司内唯一，可空则按名称生成）
     */
    private String systemCode;

    /**
     * 类型：HIS / INSURANCE / PREPOSITORY / SETTLEMENT / DEVICE / OTHER
     */
    private String systemType;

    /**
     * 允许的证书用途（逗号分隔）；为空时取全量三类
     */
    private String allowedUsages;

    /**
     * 部署方式：LOCAL / CLOUD
     */
    private String deployMode;

    /**
     * 部署位置
     */
    private String deployLocation;

    /**
     * 对接方
     */
    private String counterparty;

    /**
     * 是否由外部 CA 签发：1-外部签发（只登记台账，不由本平台签发） 0-本平台签发（默认）
     */
    private Integer externalIssued;

    private String description;
}