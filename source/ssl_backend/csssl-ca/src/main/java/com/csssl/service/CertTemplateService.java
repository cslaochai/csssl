package com.csssl.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.csssl.dto.TemplateCreateDTO;
import com.csssl.dto.TemplateUpdateDTO;
import com.csssl.entity.CaCompany;
import com.csssl.entity.CertTemplate;
import com.csssl.entity.LoginUser;
import com.csssl.mapper.CertTemplateMapper;
import com.csssl.util.CertUtil;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;

/**
 * 证书模板管理（GM/T 0034 §5.3.4 证书策略管理 / GM/T 0015 证书格式）：
 * 固化证书类型/算法/有效期/KeyUsage/EKU/策略OID，签发必须按模板进行。
 *
 * <p>模板决定证书用途与密钥用法，属策略变更，故增删改一律落审计（TEMPLATE_*）。</p>
 *
 * <p>路线A数据域：ssl_cert_template.company_uscc NULL=全局模板（所有公司可见，内置模板保持全局）；
 * 公司模板仅本公司可见。公司 SECURITY_ADMIN 创建/修改/删除仅限本公司模板（不可改全局模板）；
 * 全局 ADMIN/SECURITY_ADMIN 可管全局模板与各公司模板（模板域用 companyUscc 指定，全局建模板 companyUscc 传空=全局）。
 * 可见集过滤=全局模板 ∪ 本公司模板；RA/签发引用模板时必须校验"该模板对该公司可见"。</p>
 */
@Service
@RequiredArgsConstructor
public class CertTemplateService {

    private static final Set<String> CERT_TYPES = Set.of("SERVER", "CLIENT", "SUB_CA");
    private static final Set<String> ALGORITHMS = Set.of(CertUtil.ALG_RSA2048, CertUtil.ALG_SM2);

    private final CertTemplateMapper templateMapper;
    private final CompanyService companyService;
    private final AuditService auditService;

    /**
     * 模板对操作域是否可见：全局模板（company_uscc NULL）人人可见；公司模板仅归属公司可见；全局域（null）全可见
     */
    public static boolean visibleTo(CertTemplate tpl, String operatorCompany) {
        if (operatorCompany == null || operatorCompany.isBlank()) {
            return true;
        }
        return tpl.getCompanyUscc() == null || tpl.getCompanyUscc().isBlank() || tpl.getCompanyUscc().equals(operatorCompany);
    }

    /**
     * 模板行归属公司兜底（NULL=全局模板，审计归位用）
     */
    private static String rowCompany(CertTemplate tpl) {
        return tpl.getCompanyUscc() == null || tpl.getCompanyUscc().isBlank() ? "default" : tpl.getCompanyUscc();
    }

    /**
     * 管理权校验：公司操作者（company 非空）仅能管理"本公司"模板——全局模板（company_uscc NULL）与其他公司模板一律 403
     */
    private static void requireManaged(CertTemplate tpl, String operatorCompany) {
        if (operatorCompany == null || operatorCompany.isBlank()) {
            return;
        }
        if (tpl.getCompanyUscc() == null || tpl.getCompanyUscc().isBlank() || !tpl.getCompanyUscc().equals(operatorCompany)) {
            throw new SecurityException("权限不足：公司管理员仅能管理本公司模板");
        }
    }

    private static void addChange(List<String> changes, String label, String before, String after) {
        if (before == null ? after == null : before.equals(after)) {
            return;
        }
        changes.add(label + "：" + nz(before) + "→" + nz(after));
    }

    private static String nz(String s) {
        return s == null || s.isBlank() ? "空" : s;
    }

    /**
     * 分页查询模板（兼容入口=全量，仅全局用户经控制器到达）
     */
    public Page<CertTemplate> page(long pageNo, long pageSize, String keyword) {
        return page(pageNo, pageSize, keyword, null);
    }

    /**
     * 分页查询模板（公司域版）：companyScope=null 跨公司全量（全局用户总览，只读放行）；
     * companyScope 非空=可见集过滤——全局模板（company_uscc NULL）+ 该公司模板。
     */
    public Page<CertTemplate> page(long pageNo, long pageSize, String keyword, String companyScope) {
        LambdaQueryWrapper<CertTemplate> qw = new LambdaQueryWrapper<>();
        if (keyword != null && !keyword.isBlank()) {
            qw.and(w -> w.like(CertTemplate::getTemplateName, keyword).or()
                    .like(CertTemplate::getTemplateCode, keyword));
        }
        if (companyScope != null && !companyScope.isBlank()) {
            qw.and(w -> w.isNull(CertTemplate::getCompanyUscc).or().eq(CertTemplate::getCompanyUscc, companyScope));
        }
        qw.orderByAsc(CertTemplate::getTemplateCode);
        return templateMapper.selectPage(new Page<>(pageNo, pageSize), qw);
    }

    /**
     * 按ID查询模板
     */
    public CertTemplate detail(Long id) {
        CertTemplate tpl = templateMapper.selectById(id);
        if (tpl == null) {
            throw new IllegalArgumentException("证书模板不存在（id=" + id + "）");
        }
        return tpl;
    }

    /**
     * 按数据域取模板（RA/签发/详情引用模板的统一入口）：
     * 公司域仅可见全局模板与本公司模板，其余按"不存在"处理（不泄露他公司模板存在性）。
     */
    public CertTemplate detailVisible(Long id, String companyScope) {
        CertTemplate tpl = detail(id);
        if (!visibleTo(tpl, companyScope)) {
            throw new IllegalArgumentException("证书模板不存在（id=" + id + "）");
        }
        return tpl;
    }

    /**
     * 创建模板（仅安全管理员/系统管理员；变更落审计）。
     * tplCompany=模板归属域：公司操作者已由 effectiveCompany 锁本公司；全局操作者传 null=全局模板、
     * 非空=为该公司建模板（公司必须存在）。
     */
    public CertTemplate create(TemplateCreateDTO body, LoginUser actor, String ip,
                               String tplCompany, String operatorCompany) {
        if (tplCompany != null && !tplCompany.isBlank()) {
            companyService.get(tplCompany);
        }
        CertTemplate tpl = new CertTemplate();
        tpl.setCompanyUscc(tplCompany == null || tplCompany.isBlank() ? null : tplCompany);
        tpl.setTemplateCode(required(body.getTemplateCode(), "templateCode"));
        tpl.setTemplateName(required(body.getTemplateName(), "templateName"));
        tpl.setCertType(validateType(body.getCertType()));
        tpl.setCertUsage(validateUsage(tpl.getCertType(), body.getCertUsage()));
        tpl.setAlgorithm(validateAlgorithm(body.getAlgorithm() == null || body.getAlgorithm().isBlank()
                ? CertUtil.ALG_SM2 : body.getAlgorithm().trim().toUpperCase()));
        tpl.setValidityDays(parseDays(body.getValidityDays()));
        tpl.setKeyUsage(validateKeyUsage(body.getKeyUsage(), tpl.getAlgorithm()));
        String eku = body.getExtKeyUsage();
        if (eku != null && !eku.isBlank()) {
            // 校验 EKU 合法性（SUB_CA 不应配置 EKU）
            if ("SUB_CA".equals(tpl.getCertType())) {
                throw new IllegalArgumentException("SUB_CA 模板不应配置 EKU");
            }
            CertUtil.ekuPurpose(eku);
            tpl.setExtKeyUsage(eku.trim().toLowerCase());
        }
        tpl.setPolicyOid(blankToNull(body.getPolicyOid()));
        tpl.setBuiltin(0);
        tpl.setDescription(blankToNull(body.getDescription()));
        tpl.setCreatedAt(LocalDateTime.now());
        if (templateMapper.selectCount(new LambdaQueryWrapper<CertTemplate>()
                .eq(CertTemplate::getTemplateCode, tpl.getTemplateCode())) > 0) {
            throw new IllegalArgumentException("模板编码已存在：" + tpl.getTemplateCode());
        }
        templateMapper.insert(tpl);
        auditService.record(actor, "TEMPLATE_CREATE", String.valueOf(tpl.getId()),
                "创建证书模板：" + tpl.getTemplateCode() + "（" + tpl.getTemplateName() + "）"
                        + "，类型=" + tpl.getCertType() + "，算法=" + tpl.getAlgorithm()
                        + "，有效期=" + tpl.getValidityDays() + "天"
                        + "，KeyUsage=" + tpl.getKeyUsage() + "，EKU=" + nz(tpl.getExtKeyUsage())
                        + "，策略OID=" + nz(tpl.getPolicyOid())
                        + "，用途=" + nz(tpl.getCertUsage())
                        + "，归属=" + (tpl.getCompanyUscc() == null ? "全局" : tpl.getCompanyUscc()),
                ip, rowCompany(tpl));
        return tpl;
    }

    /**
     * 更新模板（仅安全管理员/系统管理员；内置模板可更新参数但编码与类型不可改）。
     * 数据域：公司操作者（operatorCompany 非空）仅可改本公司模板，全局模板与其他公司模板不可触碰；
     * 全局操作者可改全局模板与各公司模板。
     */
    public CertTemplate update(Long id, TemplateUpdateDTO body, LoginUser actor, String ip, String operatorCompany) {
        CertTemplate tpl = detail(id);
        requireManaged(tpl, operatorCompany);
        // 变更前后快照对比，审计 detail 只记真正变化的关键项
        String oldName = tpl.getTemplateName();
        String oldAlgorithm = tpl.getAlgorithm();
        Integer oldDays = tpl.getValidityDays();
        String oldKeyUsage = tpl.getKeyUsage();
        String oldEku = tpl.getExtKeyUsage();
        String oldPolicyOid = tpl.getPolicyOid();
        String oldCertUsage = tpl.getCertUsage();
        String oldDescription = tpl.getDescription();

        if (body.getTemplateName() != null && !body.getTemplateName().isBlank()) {
            tpl.setTemplateName(body.getTemplateName().trim());
        }
        if (body.getAlgorithm() != null && !body.getAlgorithm().isBlank()) {
            tpl.setAlgorithm(validateAlgorithm(body.getAlgorithm().trim().toUpperCase()));
        }
        if (body.getValidityDays() != null) {
            tpl.setValidityDays(parseDays(body.getValidityDays()));
        }
        if (body.getKeyUsage() != null && !body.getKeyUsage().isBlank()) {
            tpl.setKeyUsage(validateKeyUsage(body.getKeyUsage(), tpl.getAlgorithm()));
        }
        if (body.getExtKeyUsage() != null) {
            String eku = body.getExtKeyUsage();
            if (eku != null && !eku.isBlank()) {
                if ("SUB_CA".equals(tpl.getCertType())) {
                    throw new IllegalArgumentException("SUB_CA 模板不应配置 EKU");
                }
                CertUtil.ekuPurpose(eku);
                tpl.setExtKeyUsage(eku.trim().toLowerCase());
            } else {
                tpl.setExtKeyUsage(null);
            }
        }
        if (body.getCertUsage() != null) {
            tpl.setCertUsage(body.getCertUsage().isBlank() ? null
                    : validateUsage(tpl.getCertType(), body.getCertUsage()));
        }
        if (body.getPolicyOid() != null) {
            tpl.setPolicyOid(blankToNull(body.getPolicyOid()));
        }
        if (body.getDescription() != null) {
            tpl.setDescription(blankToNull(body.getDescription()));
        }
        templateMapper.updateById(tpl);
        List<String> changes = new ArrayList<>();
        addChange(changes, "名称", oldName, tpl.getTemplateName());
        addChange(changes, "算法", oldAlgorithm, tpl.getAlgorithm());
        addChange(changes, "有效期(天)", oldDays == null ? null : String.valueOf(oldDays),
                tpl.getValidityDays() == null ? null : String.valueOf(tpl.getValidityDays()));
        addChange(changes, "KeyUsage", oldKeyUsage, tpl.getKeyUsage());
        addChange(changes, "EKU", oldEku, tpl.getExtKeyUsage());
        addChange(changes, "策略OID", oldPolicyOid, tpl.getPolicyOid());
        addChange(changes, "证书用途", oldCertUsage, tpl.getCertUsage());
        addChange(changes, "描述", oldDescription, tpl.getDescription());
        auditService.record(actor, "TEMPLATE_UPDATE", String.valueOf(id),
                "更新证书模板：" + tpl.getTemplateCode() + "（" + tpl.getTemplateName() + "）"
                        + (changes.isEmpty() ? "，无字段变化" : "；变化：" + String.join("；", changes)),
                ip, rowCompany(tpl));
        return tpl;
    }

    /**
     * 删除模板（仅安全管理员/系统管理员；内置模板不可删除）。
     * 数据域：公司操作者仅可删本公司模板；全局操作者可删各公司自定义模板（全局模板同样受内置保护）。
     */
    public void delete(Long id, LoginUser actor, String ip, String operatorCompany) {
        CertTemplate tpl = detail(id);
        requireManaged(tpl, operatorCompany);
        if (tpl.getBuiltin() != null && tpl.getBuiltin() == 1) {
            throw new IllegalArgumentException("内置模板（" + tpl.getTemplateCode() + "）不可删除，可停用或改参数");
        }
        templateMapper.deleteById(id);
        auditService.record(actor, "TEMPLATE_DELETE", String.valueOf(id),
                "删除证书模板：" + tpl.getTemplateCode() + "（" + tpl.getTemplateName() + "）"
                        + "，类型=" + tpl.getCertType() + "，算法=" + tpl.getAlgorithm()
                        + "，有效期=" + tpl.getValidityDays() + "天", ip, rowCompany(tpl));
    }

    private String validateType(String type) {
        String t = type == null ? "" : type.trim().toUpperCase();
        if (!CERT_TYPES.contains(t)) {
            throw new IllegalArgumentException("证书类型仅支持 SERVER / CLIENT / SUB_CA");
        }
        return t;
    }

    private String validateAlgorithm(String algorithm) {
        if (!ALGORITHMS.contains(algorithm)) {
            throw new IllegalArgumentException("算法仅支持 RSA2048 / SM2");
        }
        return algorithm;
    }

    private String validateKeyUsage(String keyUsage, String algorithm) {
        if (keyUsage == null || keyUsage.isBlank()) {
            throw new IllegalArgumentException("证书模板必须配置 KeyUsage");
        }
        int bits = CertUtil.keyUsageBits(keyUsage);
        // SM2（EC 密钥）不能做密钥加密：GB/T 20518 下服务端用途应配 keyAgreement，避免签出无法使用的证书
        if ("SM2".equalsIgnoreCase(algorithm) && (bits & CertUtil.keyUsageBits("keyEncipherment")) != 0) {
            throw new IllegalArgumentException("SM2 证书不支持 keyEncipherment，请改用 digitalSignature,keyAgreement");
        }
        return keyUsage.trim();
    }

    /**
     * 校验证书用途：SUB_CA 模板不挂用途；其余模板若填写用途，则证书类型必须与用途默认类型自洽。
     * 留空表示存量模板（签发时按证书类型回退推断）。
     */
    private String validateUsage(String certType, String usage) {
        if (usage == null || usage.isBlank()) {
            return null;
        }
        com.csssl.enums.CertUsageEnum u = com.csssl.enums.CertUsageEnum.fromCode(usage);
        if (u == null) {
            throw new IllegalArgumentException("证书用途仅支持 PERSON_SIGN / DEVICE_COMM / SERVER_TLS / OTHER");
        }
        if ("SUB_CA".equals(certType)) {
            throw new IllegalArgumentException("SUB_CA 模板不配置证书用途");
        }
        if (u.getDefaultCertType() != null && !u.getDefaultCertType().equals(certType)) {
            throw new IllegalArgumentException("用途 " + u.getLabel() + " 要求证书类型为 "
                    + u.getDefaultCertType() + "，与当前类型 " + certType + " 不一致");
        }
        return u.getCode();
    }

    private int parseDays(Integer v) {
        int days = v == null ? 365 : v;
        if (days <= 0 || days > 36500) {
            throw new IllegalArgumentException("有效期需在 1~36500 天之间");
        }
        return days;
    }

    private String required(String v, String key) {
        if (v == null || v.isBlank()) {
            throw new IllegalArgumentException("参数 " + key + " 不能为空");
        }
        return v.trim();
    }

    private String blankToNull(String v) {
        return v == null || v.isBlank() ? null : v.trim();
    }
}
