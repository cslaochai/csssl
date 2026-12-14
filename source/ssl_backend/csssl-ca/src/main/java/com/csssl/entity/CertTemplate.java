package com.csssl.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import lombok.Data;
import lombok.EqualsAndHashCode;

/**
 * 证书模板：固化证书类型/算法/有效期/KeyUsage/EKU/策略OID（GM/T 0034 §5.3.4 证书策略管理，
 * GM/T 0015 证书格式）。签发必须按模板进行，杜绝手工拼扩展项。
 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("ssl_cert_template")
public class CertTemplate extends AuditColumns {

    @TableId(type = IdType.ASSIGN_ID)
    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;

    /**
     * 归属公司；NULL=全局模板（所有公司可用，兼容内置模板）
     */
    private String companyUscc;

    /**
     * 模板编码（唯一）：SERVER_COMM-公司通信 / DOCTOR_SIGN-医生签名 / SUB_CA-二级CA
     */
    private String templateCode;

    /**
     * 模板名称
     */
    private String templateName;

    /**
     * 证书类型：SERVER/CLIENT/SUB_CA
     */
    private String certType;

    /**
     * 证书用途：PERSON_SIGN-人员签名 DEVICE_COMM-设备通信 SERVER_TLS-服务端TLS；SUB_CA 模板为空。
     * 签发时据此与业务系统允许用途校验并写入证书台账。
     */
    private String certUsage;

    /**
     * 算法：RSA2048 / SM2
     */
    private String algorithm;

    /**
     * 默认有效期（天）
     */
    private Integer validityDays;

    /**
     * KeyUsage（逗号分隔）：digitalSignature,keyEncipherment,keyCertSign,cRLSign
     */
    private String keyUsage;

    /**
     * 扩展密钥用途 EKU：serverAuth / clientAuth（SUB_CA 置空）
     */
    private String extKeyUsage;

    /**
     * 证书策略 OID（如 1.2.156.112562.2.2.15，SM2 签名证书策略）
     */
    private String policyOid;

    /**
     * 绑定的签发 CA 宿主系统名（一个 profile 对应一张签发 CA）；NULL=公司域默认 SUB_CA
     */
    private String caSystemName;

    /**
     * 1-内置模板（不可删除） 0-自定义
     */
    private Integer builtin;

    /**
     * 模板说明
     */
    private String description;
}
