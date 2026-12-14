package com.csssl.dto;

import lombok.Data;

import java.util.List;

/**
 * 更新业务系统请求（部分更新：null=不改；系统名与所属公司不可改）。
 *
 * <p>主要用于维护系统类型、允许的证书用途、部署信息与对接方；停用用 status=0。</p>
 */
@Data
public class CaSystemUpdateDTO {

    /**
     * 目标系统ID
     */
    private Long id;

    /**
     * 系统编码（null=不改；""=清除）
     */
    private String systemCode;

    /**
     * 类型：HIS/INSURANCE/PREPOSITORY/SETTLEMENT/DEVICE/OTHER（null=不改）
     */
    private String systemType;

    /**
     * 允许的证书用途（null=不改；空列表=恢复默认三类）
     */
    private List<String> allowedUsages;

    /**
     * 部署方式：LOCAL/CLOUD（null=不改；""=清除）
     */
    private String deployMode;

    /**
     * 部署位置（null=不改；""=清除）
     */
    private String deployLocation;

    /**
     * 对接方（null=不改；""=清除）
     */
    private String counterparty;

    /**
     * 是否由外部 CA 签发：1-外部签发（只登记不签发） 0-本平台签发（null=不改）
     */
    private Integer externalIssued;

    /**
     * 1-启用 0-停用（null=不改）
     */
    private Integer status;

    /**
     * 说明（null=不改；""=清除）
     */
    private String description;
}