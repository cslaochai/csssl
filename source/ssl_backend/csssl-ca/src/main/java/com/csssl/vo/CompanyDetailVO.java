package com.csssl.vo;

import com.csssl.entity.CaCompany;
import com.fasterxml.jackson.annotation.JsonFormat;
import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 公司详情视图对象：公司档案 + 嵌套根CA状态摘要 + 保管人名单（不含份额明文）。
 */
@Data
@JsonInclude(JsonInclude.Include.NON_NULL)
public class CompanyDetailVO {

    /**
     * 统一社会信用代码：公司唯一标识
     */
    private String uscc;

    /**
     * 公司名称
     */
    private String companyName;

    /**
     * 证书主体O
     */
    private String subjectO;

    /**
     * 根CA算法：RSA2048 / SM2
     */
    private String algorithm;

    /**
     * 公司状态：ACTIVE / SUSPENDED / CLOSED
     */
    private String status;

    /**
     * 联系人姓名
     */
    private String contact;

    /**
     * 联系人手机号（列表/详情展示做掩码）
     */
    private String contactPhone;

    /**
     * 说明
     */
    private String description;

    /**
     * 创建时间
     */
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime createdAt;

    /**
     * 根CA/SUB_CA 状态摘要
     */
    private CompanyVO rootStatus;

    /**
     * 5 名密钥保管人名单（按份额编号升序；仅份额编号 + 真实姓名，不含份额明文、不含登录账号）
     */
    private List<CaSubCaHolderVO> holders;

    /**
     * 公司下的系统（证书域单元）及接入凭证一览（只读巡检；不含 secret 明文）。
     * 无凭证的系统也会列出，App ID 为空表示尚未登记。
     */
    private List<SystemBindingVO> systems;

    /**
     * 公司档案部分（rootStatus 由服务层填充）
     */
    public static CompanyDetailVO from(CaCompany company) {
        CompanyDetailVO vo = new CompanyDetailVO();
        vo.setUscc(company.getUscc());
        vo.setCompanyName(company.getCompanyName());
        vo.setSubjectO(company.getSubjectO());
        vo.setAlgorithm(company.getAlgorithm());
        vo.setStatus(company.getStatus());
        vo.setContact(company.getContact());
        vo.setContactPhone(company.getContactPhone());
        vo.setDescription(company.getDescription());
        vo.setCreatedAt(company.getCreatedAt());
        return vo;
    }

    /**
     * 公司下的系统与接入凭证绑定行（只读；secret 永不返回）。
     */
    @Data
    public static class SystemBindingVO {
        /** 系统ID */
        @JsonSerialize(using = ToStringSerializer.class)
        private Long systemId;
        /** 系统名称（= 证书主体 O） */
        private String systemName;
        /** 系统编码 */
        private String systemCode;
        /** 类型：HIS/INSURANCE/PREPOSITORY/SETTLEMENT/DEVICE/OTHER */
        private String systemType;
        /** 允许的证书用途（逗号分隔） */
        private String allowedUsages;
        /** 部署方式/位置 */
        private String deployMode;
        private String deployLocation;
        /** 对接方 */
        private String counterparty;
        /** 名下单张有效证书数（未吊销、未过期） */
        private Long certCount;
        /** 接入 App ID（未登记凭证时为空） */
        private String appId;
        /** 凭证状态：1-启用 0-停用；无凭证时为 null */
        private Integer status;
        /** 密钥版本（未登记凭证时为 null） */
        private Integer secretVersion;
        /** 最近一次调用时间 */
        private String lastUsedAt;
    }
}
