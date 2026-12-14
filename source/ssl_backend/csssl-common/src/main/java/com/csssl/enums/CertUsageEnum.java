package com.csssl.enums;

import lombok.Getter;

/**
 * 证书用途（profile 维度）：决定模板的 KeyUsage/EKU/策略 OID 与业务系统的允许范围。
 *
 * <p>用途不等于签发 CA：同一公司域下一张二级 CA 可按多个用途签发不同 profile 的证书，
 * 只有依赖方、策略或监管确有差异时才拆 CA。库表按 {@link #getCode()} 存字符串。</p>
 */
@Getter
public enum CertUsageEnum {

    /** 人员签名：医生/药师等自然人签署电子病历、处方，强调不可否认性 */
    PERSON_SIGN("PERSON_SIGN", "人员签名", "CLIENT"),
    /** 设备通信：医保前置机、自助机、物联网设备与平台互信 */
    DEVICE_COMM("DEVICE_COMM", "设备通信", "SERVER"),
    /** 服务端 TLS：业务系统对外 HTTPS 服务端身份 */
    SERVER_TLS("SERVER_TLS", "服务端TLS", "SERVER"),
    /** 其他/存量证书 */
    OTHER("OTHER", "其他", null);

    private final String code;
    private final String label;
    /** 该用途默认的证书类型（SERVER/CLIENT），null 表示不限制 */
    private final String defaultCertType;

    CertUsageEnum(String code, String label, String defaultCertType) {
        this.code = code;
        this.label = label;
        this.defaultCertType = defaultCertType;
    }

    /** 是否等于给定库值（忽略首尾空白与大小写） */
    public boolean is(String code) {
        return code != null && this.code.equalsIgnoreCase(code.trim());
    }

    /**
     * 由库值取枚举（忽略大小写/空白），未知返回 null
     */
    public static CertUsageEnum fromCode(String code) {
        if (code == null || code.isBlank()) {
            return null;
        }
        String c = code.trim().toUpperCase();
        for (CertUsageEnum u : values()) {
            if (u.code.equals(c)) {
                return u;
            }
        }
        return null;
    }

    /**
     * 解析逗号分隔的用途串，未知值抛错（用于系统台账 allowed_usages 与模板 cert_usage 校验）
     */
    public static java.util.List<CertUsageEnum> parseCsv(String csv) {
        java.util.List<CertUsageEnum> out = new java.util.ArrayList<>();
        if (csv == null || csv.isBlank()) {
            return out;
        }
        for (String part : csv.split(",")) {
            String p = part.trim();
            if (p.isEmpty()) {
                continue;
            }
            CertUsageEnum u = fromCode(p);
            if (u == null) {
                throw new IllegalArgumentException("未知的证书用途：" + p
                        + "（可选 PERSON_SIGN / DEVICE_COMM / SERVER_TLS / OTHER）");
            }
            if (!out.contains(u)) {
                out.add(u);
            }
        }
        return out;
    }
}