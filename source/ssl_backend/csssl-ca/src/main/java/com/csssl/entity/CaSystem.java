package com.csssl.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import lombok.Data;
import lombok.EqualsAndHashCode;

/**
 * 公司下的「业务系统」台账：证书的归属单元。
 *
 * <p>模型（四层）：公司（客户主体）→ 业务系统（HIS/医保平台/前置机等）→ 签发 CA（按证书用途划分）
 * → 证书。业务系统只描述"证书挂在哪个应用上"，不再与二级 CA 一一绑定：同一份二级 CA 可为多个系统
 * 签发同一用途的证书，一个系统也可持有人员签名、设备通信等多类证书。系统名称即证书主体 O，公司内唯一。
 * 根 CA 属于公司，不属于任何系统。</p>
 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("ssl_ca_system")
public class CaSystem extends AuditColumns {

    @TableId(type = IdType.ASSIGN_ID)
    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;

    /**
     * 所属公司（统一社会信用代码）
     */
    private String companyUscc;

    /**
     * 系统名称（= 证书主体 O；公司内唯一，禁止路径分隔符）
     */
    private String systemName;

    /**
     * 系统编码（公司内唯一，如 HIS / PACS / YB_FRONT）
     */
    private String systemCode;

    /**
     * 类型：HIS-院内业务 INSURANCE-医保平台 PREPOSITORY-前置机 SETTLEMENT-结算 DEVICE-设备 OTHER-其他
     */
    private String systemType;

    /**
     * 允许的证书用途（逗号分隔）：PERSON_SIGN / DEVICE_COMM / SERVER_TLS
     */
    private String allowedUsages;

    /**
     * 部署方式：LOCAL-本地 CLOUD-云上
     */
    private String deployMode;

    /**
     * 部署位置（机房/云区域）
     */
    private String deployLocation;

    /**
     * 对接方（如 国家医疗保障信息平台）
     */
    private String counterparty;

    /**
     * 证书是否由外部 CA 签发：1-外部签发（如医保前置机证书由国家医保统一 PKI 签发，
     * 本平台只登记台账与到期提醒，不得用本域 SUB_CA 签发） 0-本平台签发
     */
    private Integer externalIssued;

    /**
     * 1-启用 0-停用
     */
    private Integer status;

    /**
     * 说明（可选）
     */
    private String description;
}