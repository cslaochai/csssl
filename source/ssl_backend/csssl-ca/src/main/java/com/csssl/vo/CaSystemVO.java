package com.csssl.vo;

import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 业务系统视图（管理端列表/详情）。
 */
@Data
public class CaSystemVO {

    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;

    private String companyUscc;

    private String companyName;

    /**
     * 系统名称（= 证书主体 O）
     */
    private String systemName;

    private String systemCode;

    private String systemType;

    /**
     * 允许的证书用途（逗号分隔）
     */
    private String allowedUsages;

    private String deployMode;

    private String deployLocation;

    private String counterparty;

    /**
     * 是否由外部 CA 签发：1-外部签发（只登记台账） 0-本平台签发
     */
    private Integer externalIssued;

    private Integer status;

    private String description;

    private LocalDateTime createdAt;

    /**
     * 该系统名下证书数（列表展示用，由调用方按需填充）
     */
    private Long certCount;

    public static CaSystemVO from(com.csssl.entity.CaSystem s) {
        CaSystemVO vo = new CaSystemVO();
        vo.setId(s.getId());
        vo.setCompanyUscc(s.getCompanyUscc());
        vo.setSystemName(s.getSystemName());
        vo.setSystemCode(s.getSystemCode());
        vo.setSystemType(s.getSystemType());
        vo.setAllowedUsages(s.getAllowedUsages());
        vo.setDeployMode(s.getDeployMode());
        vo.setDeployLocation(s.getDeployLocation());
        vo.setCounterparty(s.getCounterparty());
        vo.setExternalIssued(s.getExternalIssued() == null ? 0 : s.getExternalIssued());
        vo.setStatus(s.getStatus());
        vo.setDescription(s.getDescription());
        vo.setCreatedAt(s.getCreatedAt());
        return vo;
    }
}