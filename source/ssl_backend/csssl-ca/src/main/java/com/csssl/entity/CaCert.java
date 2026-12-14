package com.csssl.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonFormat;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import lombok.Data;
import lombok.EqualsAndHashCode;

import java.time.LocalDateTime;

/**
 * CA 证书总账：根CA与所有签发证书（含吊销信息）。私钥密文落库 ssl_key_vault（SM4），不进本表。
 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("ssl_ca_cert")
public class CaCert extends AuditColumns {

    @TableId(type = IdType.ASSIGN_ID)
    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;

    /**
     * 所属公司（独立根CA域）；default=院内默认域（存量单根）
     */
    private String companyUscc;

    /**
     * 归属单位（展示口径）：院内证书=公司中文名；外部对端证书=对方机构名（如国家医疗保障信息平台）。
     * 与 companyUscc 分开，外部证书不挂公司域、不参与本公司密钥/CRL 管理。
     */
    private String ownerName;

    /**
     * 证书来源：ISSUED-本院签发 IMPORTED-外部导入（对端信任锚/平台证书，仅入台账）
     */
    private String certSource;

    /**
     * 所属系统名快照（证书主体 O；ROOT 为 NULL）。SUB_CA 行填其纳管系统名或公司名。
     */
    private String systemName;

    /**
     * 所属业务系统ID（ssl_ca_system.id；ROOT 为 NULL）
     */
    @JsonSerialize(using = ToStringSerializer.class)
    private Long systemId;

    /**
     * 证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS OTHER-其他
     */
    private String certUsage;

    /**
     * 证书序列号（16进制，唯一）
     */
    private String serialHex;

    /**
     * 主体CN（颁发给谁）
     */
    private String subjectCn;

    /**
     * 证书类型：ROOT-根CA SUB_CA-二级CA SERVER-服务端 CLIENT-客户端
     */
    private String certType;

    /**
     * 算法：RSA2048 / SM2
     */
    private String algorithm;

    /**
     * 签发者CN
     */
    private String issuerCn;

    /**
     * SAN列表（DNS/IP，逗号分隔）
     */
    private String san;

    /**
     * 生效时间
     */
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime validFrom;

    /**
     * 过期时间
     */
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime validTo;

    /**
     * 状态：VALID-有效 REVOKED-已吊销 EXPIRED-已过期
     */
    private String status;

    /**
     * 吊销原因
     */
    private String revokeReason;

    /**
     * 吊销时间
     */
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss")
    private LocalDateTime revokedAt;

    /**
     * 证书PEM（公钥证书，可入库）
     */
    private String certPem;

    /**
     * 用途说明
     */
    private String description;

    /**
     * 签发所用证书模板ID（GM/T 0034 §5.3.4，可空=直签未走模板）
     */
    @JsonSerialize(using = ToStringSerializer.class)
    private Long templateId;
}
