package com.csssl.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.csssl.dto.CaSystemCreateDTO;
import com.csssl.entity.CaCompany;
import com.csssl.entity.CaSystem;
import com.csssl.entity.LoginUser;
import com.csssl.enums.SystemTypeEnum;
import com.csssl.mapper.CaSystemMapper;
import com.csssl.vo.CaSystemVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

/**
 * 公司下的「业务系统」台账管理：系统名称即证书主体 O，公司内唯一。
 *
 * <p>层级：公司（客户主体）→ 业务系统（证书归属单元）→ 证书。业务系统只回答"证书挂在哪个应用上"，
 * 与二级 CA 解耦：同一张二级 CA 可为多个系统签发证书；证书用途由证书模板（profile）决定，
 * 不在系统上设白名单。根 CA 仍归公司。</p>
 *
 * <p>为兼容存量数据，系统名不做外键约束；历史证书行的 system_name 允许为 NULL。</p>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class CaSystemService {

    private final CaSystemMapper systemMapper;
    private final CompanyService companyService;
    private final AuditService auditService;

    /**
     * 该公司下的全部系统名（按 id 升序，即创建时间正序）。
     */
    public List<String> listSystemNames(String companyUscc) {
        if (companyUscc == null || companyUscc.isBlank()) {
            throw new IllegalArgumentException("参数 companyUscc 不能为空");
        }
        String company = companyUscc.trim();
        return systemMapper.selectList(new LambdaQueryWrapper<CaSystem>()
                        .eq(CaSystem::getCompanyUscc, company)
                        .orderByAsc(CaSystem::getId))
                .stream()
                .map(CaSystem::getSystemName)
                .toList();
    }

    /**
     * 该公司首个系统名（按 id 升序）；一个系统都没有时，用公司主体 O 补建一个并返回（存量公司兼容）。
     *
     * <p>仅用于 CRL/OCSP 等按系统域定位的历史链路；签发链路必须使用 {@link #requireById} 显式指定系统。</p>
     */
    public String firstSystemName(String companyUscc) {
        if (companyUscc == null || companyUscc.isBlank()) {
            throw new IllegalArgumentException("参数 companyUscc 不能为空");
        }
        String company = companyUscc.trim();
        List<String> names = listSystemNames(company);
        if (!names.isEmpty()) {
            return names.get(0);
        }
        CaCompany companyRow = companyService.findByUscc(company);
        String fallback = companyRow == null ? null : companyRow.getSubjectO();
        if (fallback == null || fallback.isBlank()) {
            throw new IllegalArgumentException("该公司尚无系统且缺少主体O，无法定位系统，请先新增系统");
        }
        CaSystem created = getOrCreate(company, fallback, "存量公司自动补建的首个系统", null, null);
        return created.getSystemName();
    }

    /**
     * 该公司下的全部系统（按创建时间正序）。
     */
    public List<CaSystemVO> listByCompany(String companyUscc) {
        if (companyUscc == null || companyUscc.isBlank()) {
            throw new IllegalArgumentException("参数 companyUscc 不能为空");
        }
        String company = companyUscc.trim();
        List<CaSystem> rows = systemMapper.selectList(new LambdaQueryWrapper<CaSystem>()
                .eq(CaSystem::getCompanyUscc, company)
                .orderByAsc(CaSystem::getId));
        String companyName = companyName(company);
        List<CaSystemVO> out = new ArrayList<>(rows.size());
        for (CaSystem s : rows) {
            CaSystemVO vo = CaSystemVO.from(s);
            vo.setCompanyName(companyName);
            out.add(vo);
        }
        return out;
    }

    /**
     * 更新系统档案（部分更新）：类型、部署信息、对接方、状态、说明；系统名与公司不可改。
     */
    public CaSystemVO update(com.csssl.dto.CaSystemUpdateDTO body, LoginUser actor, String ip) {
        if (body.getId() == null) {
            throw new IllegalArgumentException("参数 id 不能为空");
        }
        CaSystem row = systemMapper.selectById(body.getId());
        if (row == null) {
            throw new IllegalArgumentException("系统不存在（id=" + body.getId() + "）");
        }
        String company = row.getCompanyUscc();
        if (body.getSystemCode() != null) {
            String code = body.getSystemCode().isBlank() ? null : normalizeCode(body.getSystemCode(), row.getSystemName());
            if (code != null && !code.equals(row.getSystemCode()) && existsCode(company, code)) {
                throw new IllegalArgumentException("该公司下已存在相同系统编码：" + code);
            }
            row.setSystemCode(code);
        }
        if (body.getSystemType() != null) {
            row.setSystemType(SystemTypeEnum.normalize(body.getSystemType()));
        }
        if (body.getDeployMode() != null) {
            row.setDeployMode(body.getDeployMode().isBlank() ? null : normalizeDeployMode(body.getDeployMode()));
        }
        if (body.getDeployLocation() != null) {
            row.setDeployLocation(trimToNull(body.getDeployLocation(), 128));
        }
        if (body.getCounterparty() != null) {
            row.setCounterparty(trimToNull(body.getCounterparty(), 128));
        }
        if (body.getStatus() != null) {
            if (body.getStatus() != 0 && body.getStatus() != 1) {
                throw new IllegalArgumentException("状态只支持 1-启用 / 0-停用");
            }
            row.setStatus(body.getStatus());
        }
        if (body.getDescription() != null) {
            row.setDescription(trimToNull(body.getDescription(), 500));
        }
        systemMapper.updateById(row);
        auditService.record(actor, "SYSTEM_UPDATE", row.getSystemName(),
                "更新业务系统：" + row.getSystemName() + "（公司=" + company
                        + "，类型=" + row.getSystemType() + "，状态=" + row.getStatus() + "）", ip, company);
        log.info("[系统] 已更新 company={} system={}", company, row.getSystemName());
        CaSystemVO vo = CaSystemVO.from(row);
        vo.setCompanyName(companyName(company));
        return vo;
    }

    /**
     * 新增系统（公司内系统名、系统编码都唯一）。
     */
    public CaSystemVO create(CaSystemCreateDTO dto, LoginUser actor, String ip) {
        String company = requireCompany(dto.getCompanyUscc());
        String name = normalizeName(dto.getSystemName());
        if (exists(company, name)) {
            throw new IllegalArgumentException("该公司下已存在同名系统：" + name);
        }
        String code = normalizeCode(dto.getSystemCode(), name);
        if (code != null && existsCode(company, code)) {
            throw new IllegalArgumentException("该公司下已存在相同系统编码：" + code);
        }
        String type = SystemTypeEnum.normalize(dto.getSystemType());
        CaSystem row = insert(company, name, code, type, dto.getDeployMode(),
                dto.getDeployLocation(), dto.getCounterparty(),
                dto.getDescription(), actor);
        auditService.record(actor, "SYSTEM_CREATE", name,
                "新增业务系统：" + name + "（公司=" + company + "，类型=" + type + "）", ip, company);
        log.info("[系统] 已新增 company={} system={} type={}", company, name, type);
        CaSystemVO vo = CaSystemVO.from(row);
        vo.setCompanyName(companyName(company));
        return vo;
    }

    /**
     * 幂等取系统：存在直接返回，不存在则创建（默认类型 OTHER）。
     */
    public CaSystem getOrCreate(String companyUscc, String systemName, String description,
                                LoginUser actor, String ip) {
        return getOrCreate(companyUscc, systemName, "OTHER", null, description, actor);
    }

    /**
     * 幂等取系统（指定类型、对接方）：建公司时创建首个系统、存量补齐走这里。
     */
    public CaSystem getOrCreate(String companyUscc, String systemName, String systemType,
                                String counterparty, String description,
                                LoginUser actor) {
        String company = requireCompany(companyUscc);
        String name = normalizeName(systemName);
        CaSystem existing = find(company, name);
        if (existing != null) {
            return existing;
        }
        return insert(company, name, null, SystemTypeEnum.normalize(systemType),
                null, null, counterparty, description, actor);
    }

    /**
     * 取该公司首个系统；一个系统都没有时，用公司主体 O 补建一个（存量公司兼容）。
     */
    public CaSystem firstOrCreateForCompany(String companyUscc, LoginUser actor, String ip) {
        String company = requireCompany(companyUscc);
        List<CaSystem> rows = systemMapper.selectList(new LambdaQueryWrapper<CaSystem>()
                .eq(CaSystem::getCompanyUscc, company)
                .orderByAsc(CaSystem::getId)
                .last("LIMIT 1"));
        if (!rows.isEmpty()) {
            return rows.get(0);
        }
        CaCompany companyRow = companyService.findByUscc(company);
        String fallback = companyRow == null ? null : companyRow.getSubjectO();
        if (fallback == null || fallback.isBlank()) {
            throw new IllegalArgumentException("该公司尚无系统且缺少主体O，无法自动补建，请先新增系统");
        }
        return getOrCreate(company, fallback, "存量公司自动补建的首个系统", actor, ip);
    }

    /**
     * 登记接入凭证时校验系统存在（系统名是证书域的业务键）。
     */
    public CaSystem requireByName(String companyUscc, String systemName) {
        String company = companyUscc == null ? null : companyUscc.trim();
        String name = normalizeName(systemName);
        CaSystem row = find(company, name);
        if (row == null) {
            throw new IllegalArgumentException("系统不存在：" + name + "（公司=" + company + "），请先新增系统");
        }
        requireEnabled(row);
        return row;
    }

    /**
     * 按系统ID取系统并校验归属公司、启用状态（申请提交与签发链路的准入校验）。
     */
    public CaSystem requireById(String companyUscc, Long systemId) {
        String company = requireCompany(companyUscc);
        if (systemId == null) {
            throw new IllegalArgumentException("必须指定目标业务系统");
        }
        CaSystem row = systemMapper.selectById(systemId);
        if (row == null || !Objects.equals(company, row.getCompanyUscc())) {
            throw new IllegalArgumentException("业务系统不存在或不属于该公司：" + systemId);
        }
        requireEnabled(row);
        return row;
    }

    /**
     * 按ID取系统（不做公司校验，供回显历史单据使用），不存在返回 null。
     */
    public CaSystem findById(Long systemId) {
        return systemId == null ? null : systemMapper.selectById(systemId);
    }

    /**
     * 人员签名证书的默认归属系统：取该公司第一个系统（没有则用主体 O 补建）。
     *
     * <p>人不属于任何业务系统，归属仅用于证书台账落库。</p>
     */
    public CaSystem firstIssuableForCompany(String companyUscc) {
        String company = requireCompany(companyUscc);
        List<CaSystem> rows = systemMapper.selectList(new LambdaQueryWrapper<CaSystem>()
                .eq(CaSystem::getCompanyUscc, company)
                .orderByAsc(CaSystem::getId)
                .last("LIMIT 1"));
        if (!rows.isEmpty()) {
            return rows.get(0);
        }
        return firstOrCreateForCompany(company, null, null);
    }

    private void requireEnabled(CaSystem row) {
        if (row.getStatus() != null && row.getStatus() != 1) {
            throw new IllegalArgumentException("系统已停用：" + row.getSystemName());
        }
    }

    private CaSystem insert(String company, String name, String code, String type,
                            String deployMode, String deployLocation, String counterparty,
                            String description, LoginUser actor) {
        CaSystem row = new CaSystem();
        row.setCompanyUscc(company);
        row.setSystemName(name);
        row.setSystemCode(code);
        row.setSystemType(type);
        row.setDeployMode(normalizeDeployMode(deployMode));
        row.setDeployLocation(trimToNull(deployLocation, 128));
        row.setCounterparty(trimToNull(counterparty, 128));
        row.setStatus(1);
        row.setDescription(trimToNull(description, 500));
        row.setCreatedAt(LocalDateTime.now());
        if (actor != null) {
            row.setCreatedByUserId(actor.getUserId());
            row.setCreatedByName(actor.getRealName());
        }
        systemMapper.insert(row);
        return row;
    }

    private boolean exists(String company, String name) {
        return find(company, name) != null;
    }

    private boolean existsCode(String company, String code) {
        return systemMapper.selectCount(new LambdaQueryWrapper<CaSystem>()
                .eq(CaSystem::getCompanyUscc, company)
                .eq(CaSystem::getSystemCode, code)) > 0;
    }

    private CaSystem find(String company, String name) {
        return systemMapper.selectOne(new LambdaQueryWrapper<CaSystem>()
                .eq(CaSystem::getCompanyUscc, company)
                .eq(CaSystem::getSystemName, name)
                .last("LIMIT 1"));
    }

    private String requireCompany(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException("必须指定所属公司");
        }
        String company = raw.trim();
        if (!CaCompany.LEGACY_NAMESPACE.equals(company)) {
            CaCompany row = companyService.findByUscc(company);
            if (row == null) {
                throw new IllegalArgumentException("公司不存在：" + company);
            }
        }
        return company;
    }

    private String companyName(String companyUscc) {
        CaCompany row = companyService.findByUscc(companyUscc);
        return row == null ? null : row.getCompanyName();
    }

    /**
     * 系统名会用于后续拼 vault 的 rel_dir 与证书 DN 的 O，禁止路径分隔符与控制字符。
     */
    private static String normalizeName(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException("系统名称不能为空");
        }
        String name = raw.trim();
        if (name.length() > 128) {
            throw new IllegalArgumentException("系统名称不超过128字符");
        }
        if (name.contains("/") || name.contains("\\") || name.contains("..")
                || name.chars().anyMatch(c -> Character.isISOControl(c))) {
            throw new IllegalArgumentException("系统名称不能包含路径分隔符或控制字符");
        }
        return name;
    }

    /**
     * 系统编码：字母数字与下划线，2-64位；为空时由系统名生成（非字母数字转下划线并截断）。
     */
    private static String normalizeCode(String raw, String systemName) {
        String code = raw == null ? "" : raw.trim().toUpperCase();
        if (code.isEmpty()) {
            String generated = systemName.replaceAll("[^A-Za-z0-9]+", "_").toUpperCase();
            generated = generated.replaceAll("^_+|_+$", "");
            if (generated.isEmpty()) {
                return null;
            }
            return generated.length() > 64 ? generated.substring(0, 64) : generated;
        }
        if (!code.matches("^[A-Z0-9_]{2,64}$")) {
            throw new IllegalArgumentException("系统编码只允许字母、数字与下划线，长度 2-64");
        }
        return code;
    }

    private static String normalizeDeployMode(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String mode = raw.trim().toUpperCase();
        if (!"LOCAL".equals(mode) && !"CLOUD".equals(mode)) {
            throw new IllegalArgumentException("部署方式只支持 LOCAL / CLOUD");
        }
        return mode;
    }

    private static String trimToNull(String raw, int maxLength) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String v = raw.trim();
        if (v.length() > maxLength) {
            throw new IllegalArgumentException("字段长度超过上限 " + maxLength + "：" + v);
        }
        return v;
    }
}