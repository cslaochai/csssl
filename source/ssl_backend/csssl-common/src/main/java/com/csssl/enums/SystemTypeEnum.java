package com.csssl.enums;

import lombok.Getter;

/**
 * 业务系统类型：历史枚举，早期按院内口径给系统分类，对跨法人发证没有实质作用。
 *
 * <p>前端已不再录入与展示，仅在落库时做一次归一化，保证存量脏值不阻塞台账维护；未知值一律落到 OTHER。</p>
 */
@Getter
public enum SystemTypeEnum {

    HIS("HIS", "院内业务系统"),
    INSURANCE("INSURANCE", "医保平台"),
    PREPOSITORY("PREPOSITORY", "前置机"),
    SETTLEMENT("SETTLEMENT", "结算系统"),
    DEVICE("DEVICE", "设备/终端"),
    OTHER("OTHER", "其他");

    private final String code;
    private final String label;

    SystemTypeEnum(String code, String label) {
        this.code = code;
        this.label = label;
    }

    /**
     * 由库值取枚举（忽略大小写/空白），未知或空返回 {@link #OTHER}
     */
    public static SystemTypeEnum fromCode(String code) {
        if (code == null || code.isBlank()) {
            return OTHER;
        }
        String c = code.trim().toUpperCase();
        for (SystemTypeEnum t : values()) {
            if (t.code.equals(c)) {
                return t;
            }
        }
        return OTHER;
    }

    public static String normalize(String code) {
        return fromCode(code).getCode();
    }
}