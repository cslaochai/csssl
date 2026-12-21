package com.csssl.util;

import cn.hutool.core.util.HexUtil;
import cn.hutool.crypto.asymmetric.KeyType;
import cn.hutool.crypto.asymmetric.SM2;
import cn.hutool.crypto.digest.DigestUtil;
import jakarta.annotation.PostConstruct;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.bouncycastle.asn1.gm.GMNamedCurves;
import org.bouncycastle.asn1.x9.X9ECParameters;
import org.bouncycastle.crypto.engines.SM2Engine;
import org.bouncycastle.crypto.params.ECDomainParameters;
import org.bouncycastle.math.ec.ECPoint;
import org.springframework.stereotype.Component;
import com.csssl.config.CssslProperties;

import java.math.BigInteger;
import java.nio.charset.StandardCharsets;
import java.util.regex.Pattern;

/**
 * 登录口令传输加密实现：SM2 国密（C1C3C2），把前端密文还原成明文口令。
 * 与 cslk HIS / csmig 的 PasswordCipherService 同实现（前端 sm-crypto doEncrypt(plain, pub, 1) 对齐）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class Sm2Util {

    /** 未压缩公钥点前缀 */
    private static final String C1_PREFIX = "04";
    /** C1 段 64 字节（不含 04 前缀）+ C3 段 32 字节 = 96 字节；最短明文 1 字节 */
    private static final int MIN_CIPHER_HEX_LEN = 2 * (96 + 1);
    /** 口令最长 64 字节（UTF-8） */
    private static final int MAX_PLAIN_BYTES = 64;
    private static final int MAX_CIPHER_HEX_LEN = 2 * (96 + MAX_PLAIN_BYTES);

    private static final Pattern HEX = Pattern.compile("^[0-9a-fA-F]+$");

    private final CssslProperties cssslProperties;

    @Getter
    private volatile String privateKeyHex;
    @Getter
    private volatile String publicKeyHex;
    /** 公钥指纹，前端用来判断"公钥换了要不要重拉" */
    @Getter
    private volatile String keyId;

    /** 由私钥推导公钥：Q = dG */
    private static String derivePublicKey(String privateKeyHex) {
        ECDomainParameters domain = sm2Domain();
        ECPoint q = domain.getG().multiply(new BigInteger(privateKeyHex, 16)).normalize();
        return pointToHex(q);
    }

    /** 椭圆曲线点 → 未压缩公钥点文本（04 前缀 + X + Y，各补零到 64 位十六进制） */
    private static String pointToHex(ECPoint point) {
        return C1_PREFIX
                + leftPad64(point.getAffineXCoord().toBigInteger().toString(16))
                + leftPad64(point.getAffineYCoord().toBigInteger().toString(16));
    }

    /** SM2 推荐曲线的域参数 */
    private static ECDomainParameters sm2Domain() {
        X9ECParameters params = GMNamedCurves.getByName("sm2p256v1");
        return new ECDomainParameters(params.getCurve(), params.getG(), params.getN(), params.getH());
    }

    /** 坐标文本左侧补零到 64 位十六进制（定长 32 字节） */
    private static String leftPad64(String hex) {
        if (hex.length() >= 64) {
            return hex;
        }
        return "0".repeat(64 - hex.length()) + hex;
    }

    /**
     * 启动期装配密钥对：私钥必须配置，缺失或格式非法直接拒绝启动。
     *
     * <p>以前私钥留空会临时生成一对，重启即换钥——前端缓存的公钥当场失效、多实例随机解不开，
     * 而且只在运行期暴露。现在改为启动期失败。
     */
    @PostConstruct
    public void init() {
        String prv = cssslProperties.getSecurity().getSm2().getPrivateKey();
        if (prv == null || prv.isBlank()) {
            throw new IllegalStateException("未配置 csssl.security.sm2.private-key：登录口令 SM2 加密必须使用固定私钥，"
                    + "禁止启动时临时生成（重启后前端缓存的公钥失效，多实例部署会随机登录失败）");
        }
        String trimmed = prv.trim();
        if (trimmed.length() != 64 || !HEX.matcher(trimmed).matches()) {
            throw new IllegalStateException(
                    "csssl.security.sm2.private-key 必须是 64 位十六进制 SM2 私钥，当前长度=" + trimmed.length());
        }
        String derived = derivePublicKey(trimmed);
        String pub = cssslProperties.getSecurity().getSm2().getPublicKey();
        String configuredPub = (pub == null || pub.isBlank()) ? null : pub.trim();
        if (configuredPub != null && !configuredPub.toLowerCase().equals(derived)) {
            throw new IllegalStateException("csssl.security.sm2.public-key 与 private-key 不是同一对："
                    + "前端会拿错公钥加密，登录密码必然解密失败");
        }
        this.privateKeyHex = trimmed.toLowerCase();
        this.publicKeyHex = (configuredPub == null ? derived : configuredPub.toLowerCase());
        this.keyId = DigestUtil.sha256Hex(this.publicKeyHex).substring(0, 16);
        log.info("[登录加密] SM2 就绪，keyId={}，公钥={}...", keyId, publicKeyHex.substring(0, 16));
    }

    /**
     * 解密前端传来的口令密文。
     *
     * @param cipherHex sm-crypto 的 {@code doEncrypt} 输出（十六进制，不带 04 前缀）
     * @return 明文口令
     */
    public String decryptPassword(String cipherHex) {
        if (cipherHex == null || cipherHex.isBlank()) {
            throw new IllegalArgumentException("登录密码不能为空");
        }
        String cipher = cipherHex.trim();
        if (!HEX.matcher(cipher).matches()
                || cipher.length() % 2 != 0
                || cipher.length() < MIN_CIPHER_HEX_LEN
                || cipher.length() > MAX_CIPHER_HEX_LEN) {
            throw new IllegalArgumentException("登录密码未加密传输，已被拒绝，请刷新页面后重试");
        }

        String fullHex = C1_PREFIX + cipher;
        try {
            SM2 sm2 = new SM2(privateKeyHex, publicKeyHex);
            sm2.setMode(SM2Engine.Mode.C1C3C2);
            byte[] plain = sm2.decrypt(HexUtil.decodeHex(fullHex), KeyType.PrivateKey);
            if (plain == null || plain.length == 0) {
                throw new IllegalArgumentException("登录密码密文解析失败，请刷新页面后重试");
            }
            String password = new String(plain, StandardCharsets.UTF_8);
            if (password.isEmpty()) {
                throw new IllegalArgumentException("登录密码密文解析失败，请刷新页面后重试");
            }
            return password;
        } catch (IllegalArgumentException e) {
            throw e;
        } catch (Exception e) {
            log.warn("[登录加密] SM2 解密失败，keyId={}，密文长度={}，原因={}", keyId, cipher.length(), e.getMessage());
            throw new IllegalArgumentException("登录密码密文解析失败，请刷新页面后重试");
        }
    }
}
