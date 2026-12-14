package com.csssl.dto;

import jakarta.validation.constraints.NotBlank;

/**
 * 外部证书登记入参（外部 CA 已签发的证书，本平台只做台账与到期提醒）。
 *
 * <p>厂商对应：Keyfactor/Venafi 的「imported certificate / discovered certificate」，
 * 只有清单与生命周期治理，不参与本域签发、不进本域 CRL。</p>
 */
public class CertImportDTO {

    /**
     * 归属公司（统一社会信用代码）
     */
    @NotBlank(message = "companyUscc 不能为空")
    private String companyUscc;

    /**
     * 归属业务系统（ssl_ca_system.id）；外部签发系统（如医保前置机）也允许，正是它的用途
     */
    private Long systemId;

    /**
     * 证书用途：PERSON_SIGN / DEVICE_COMM / SERVER_TLS / OTHER；留空按证书类型推断
     */
    private String certUsage;

    /**
     * 证书 PEM（必须是公钥证书；含私钥的 PEM 一律拒绝）
     */
    @NotBlank(message = "certPem 不能为空")
    private String certPem;

    /**
     * 归属单位 / 对端机构（如 国家医疗保障信息平台）
     */
    private String ownerName;

    /**
     * 登记说明
     */
    private String description;

    public String getCompanyUscc() {
        return companyUscc;
    }

    public void setCompanyUscc(String companyUscc) {
        this.companyUscc = companyUscc;
    }

    public Long getSystemId() {
        return systemId;
    }

    public void setSystemId(Long systemId) {
        this.systemId = systemId;
    }

    public String getCertUsage() {
        return certUsage;
    }

    public void setCertUsage(String certUsage) {
        this.certUsage = certUsage;
    }

    public String getCertPem() {
        return certPem;
    }

    public void setCertPem(String certPem) {
        this.certPem = certPem;
    }

    public String getOwnerName() {
        return ownerName;
    }

    public void setOwnerName(String ownerName) {
        this.ownerName = ownerName;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }
}