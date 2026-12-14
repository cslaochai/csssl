package com.csssl.enums;

import lombok.Getter;

/**
 * 业务系统类型：只用于分类展示与筛选，不决定签发链路。
 *
 * <p>库表按 {@link #getCode()} 存字符串；未知值一律落到 OTHER，避免脏数据阻塞台账维护。</p>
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