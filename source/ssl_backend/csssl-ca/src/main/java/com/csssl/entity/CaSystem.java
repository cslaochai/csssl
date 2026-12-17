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
     * 历史字段：早期按院内口径给系统打标签（HIS/医保/前置机…），对跨机构发证没有实质作用，
     * 前端已不再录入与展示；存量值一律按 OTHER 兜底，读写保持兼容。
     */
    private String systemType;

    /**
     * 历史字段：部署方式（LOCAL-本地 CLOUD-云上）。纯台账备注，不参与签发与鉴权，前端已不再录入。
     */
    private String deployMode;

    /**
     * 历史字段：部署位置（机房/云区域）。同上，仅存量兼容。
     */
    private String deployLocation;

    /**
     * 历史字段：对接方。同上，仅存量兼容。
     */
    private String counterparty;

    /**
     * 1-启用 0-停用
     */
    private Integer status;

    /**
     * 说明（可选）
     */
    private String description;
}