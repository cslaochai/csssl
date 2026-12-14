package com.csssl.vo;

import com.csssl.entity.CaCert;
import com.fasterxml.jackson.annotation.JsonFormat;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 证书视图对象：管理后台列表/详情渲染用，不携带私钥。
 */
@Data
public class CertVO {

    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;
    private String companyUscc;
    /** 公司中文名（展示用，后端填充；存量 default 域无归属时为 null） */
    private String companyName;
    /** 归属单位（院内=公司名；外部对端=对方机构名，如国家医疗保障信息平台） */
    private String ownerName;
    /** 证书来源：ISSUED-本院签发 IMPORTED-外部导入 */
    private String certSource;
    private String serialHex;
    private String subjectCn;
    private String certType;
    /** 证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS */
    private String certUsage;
    /** 所属业务系统ID / 名称快照（ROOT 为空） */
    @JsonSerialize(using = ToStringSerializer.class)
    private Long systemId;
    private String systemName;
    private String algorithm;
    private String issuerCn;
    private String san;
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime validFrom;
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime validTo;
    private String status;
    private String revokeReason;
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime revokedAt;
    private String description;
    /** 员工编号（主体 DN 的 OU，人员签名证书的身份锚点；仅详情接口回填，CA/外部导入证书为 null） */
    private String employeeNo;
    /** 签发人中文姓名（业务表姓名快照；未登录的系统签发为「系统」） */
    private String createdByName;
    /** 私钥是否在 CA 侧保险库（在线签发=true；CSR/公钥直签=false 私钥由申请方自持） */
    private Boolean keyHeld;
    /** 叶子证书 PEM（BEGIN CERTIFICATE 单段）；仅详情接口回填，列表不带，避免撑大分页响应 */
    private String certPem;
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime createdAt;

    public static CertVO from(CaCert c) {
        CertVO vo = new CertVO();
        vo.setId(c.getId());
        vo.setCompanyUscc(c.getCompanyUscc());
        vo.setOwnerName(c.getOwnerName());
        vo.setCertSource(c.getCertSource());
        vo.setSerialHex(c.getSerialHex());
        vo.setSubjectCn(c.getSubjectCn());
        vo.setCertType(c.getCertType());
        vo.setCertUsage(c.getCertUsage());
        vo.setSystemId(c.getSystemId());
        vo.setSystemName(c.getSystemName());
        vo.setAlgorithm(c.getAlgorithm());
        vo.setIssuerCn(c.getIssuerCn());
        vo.setSan(c.getSan());
        vo.setValidFrom(c.getValidFrom());
        vo.setValidTo(c.getValidTo());
        vo.setStatus(c.getStatus());
        vo.setRevokeReason(c.getRevokeReason());
        vo.setRevokedAt(c.getRevokedAt());
        vo.setDescription(c.getDescription());
        vo.setCreatedByName(c.getCreatedByName());
        vo.setCreatedAt(c.getCreatedAt());
        return vo;
    }
}
