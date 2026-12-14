package com.csssl.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.csssl.config.CssslProperties;
import com.csssl.config.CompanyVaultResolver;
import com.csssl.entity.CaCert;
import com.csssl.entity.CaCompany;
import com.csssl.entity.CrlState;
import com.csssl.enums.CompanyStatusEnum;
import com.csssl.mapper.CaCertMapper;
import com.csssl.mapper.CrlStateMapper;
import com.csssl.util.CertUtil;
import com.csssl.util.PemUtil;
import com.csssl.vo.CertVO;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.cert.X509CRL;
import java.security.cert.X509Certificate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 吊销列表（CRL）：由各公司域的服务签发二级CA（SUB_CA）私钥签名，判重发布，per-company 独立。
 * <ul>
 *   <li>公司域（路线A）：ssl_crl_state 每公司一行（company_uscc 逻辑唯一，SELECT ... FOR UPDATE by company_uscc 行锁），
 *       编号单调与判重指纹均 per-company；default 域沿用存量行（id=1）与存量路径
 *       store-dir/crl/current.pem，无参入口全部委托 default，行为逐字节不变；
 *       非 default 落盘 store-dir/companies/{companyUscc}/crl/current.pem。</li>
 *   <li>判重：对「吊销+挂起」序列集合排序后算 SHA-256 指纹，指纹未变则复用现有 crl_number
 *       与已发布 CRL（current.pem 直接回读），公开端点不再"每次 GET 自增 CRLNumber"。</li>
 *   <li>全量 CRL：thisUpdate/nextUpdate + 单调递增 CRLNumber（RFC 5280 §5.2.3），30 天发布周期，
 *       nextUpdate 进入续期窗口时由每日定时任务主动重签（重签必须递增编号，否则依赖方按过期缓存拒收）。</li>
 *   <li>增量 CRL（dCRL）：仅含自该公司域最近一次全量发布以来新增的吊销/挂起条目，携带 DeltaCRLIndicator
 *       （RFC 5280 §5.2.4）指向基础全量编号；增量编号瞬态（基础+1），不推进全量状态行。</li>
 *   <li>合规点：SUSPENDED/CLOSED 公司的历史证书仍须可吊销、可查询——发布/下载端点不因公司状态关闭，
 *       公司状态门禁只作用于签发（见 {@link CertService}）。</li>
 * </ul>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class CrlService {

    /**
     * 全量 CRL 发布周期（天，行业 CRL 24h~7天发布为标配，此处沿用现有 30 天缓存窗口）
     */
    private static final int FULL_CRL_NEXT_UPDATE_DAYS = 30;
    /**
     * 增量 CRL 发布周期（天）：增量比全量更频，依赖方按此缓存增量
     */
    private static final int DELTA_CRL_NEXT_UPDATE_DAYS = 1;
    /**
     * 全量 CRL 续期窗口（天）：nextUpdate 距当前不足此值时主动重签，避免依赖方拉到临界过期 CRL
     */
    private static final int REPUBLISH_AHEAD_DAYS = 7;
    private final CaCertMapper certMapper;
    private final CrlStateMapper crlStateMapper;
    private final CaService caService;
    private final CompanyService companyService;
    private final CaSystemService caSystemService;
    private final CssslProperties props;
    private final ObjectMapper objectMapper;
    private final TransactionTemplate transactionTemplate;
    /**
     * 公司目录解析：default → store-dir；其他 → store-dir/companies/{companyUscc}（与 CaService 约定同源）
     */
    private final CompanyVaultResolver companyVaults;

    /**
     * 判重指纹：序列集合（去重升序）SHA-256。只取序列不含原因码——原因变更随到期续发自然带出
     */
    private static String fingerprintOf(List<CaCert> revoked) {
        String joined = revoked.stream()
                .map(c -> c.getSerialHex().toLowerCase(Locale.ROOT))
                .distinct()
                .sorted()
                .collect(Collectors.joining("\n"));
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest(joined.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException("CRL 指纹计算失败: " + e.getMessage(), e);
        }
    }

    private static LocalDateTime toLocal(Date date) {
        return date.toInstant().atZone(ZoneId.systemDefault()).toLocalDateTime();
    }

    /**
     * 系统名用于拼 vault 的目录层级，禁止路径分隔符与控制字符；与 CaSystemService 口径一致
     */
    private static String sanitize(String s) {
        if (s == null) {
            return "unknown";
        }
        return s.replace("/", "_").replace("\\", "_").replace(":", "_")
                .replace("*", "_").replace("?", "_").replace("\"", "_")
                .replace("<", "_").replace(">", "_").replace("|", "_")
                .chars().filter(c -> !Character.isISOControl(c)).mapToObj(c -> String.valueOf((char) c))
                .collect(Collectors.joining());
    }

    /**
     * 应纳入 CRL 的证书：**按签发 CA 归属**——该 SUB_CA 签出（issuer_cn 相同）的已吊销（REVOKED）+ 挂起（FROZEN）；
     * 排除 ROOT/SUB_CA（由上一级CA管理）。
     * 二级CA 与业务系统解耦后，一张 SUB_CA 签出的证书可能分布在多个业务系统，按系统过滤会漏吊销项，
     * 所以这里以签发者主体为唯一口径（这也是 PKI 的规范做法：CRL 属于 CA，不属于业务应用）。
     */
    public List<CaCert> revokedList(String companyUscc, String systemName) {
        String domain = caService.subCaHostSystem(companyUscc, systemName);
        String issuerCn;
        try {
            issuerCn = caService.signingSubCa(companyUscc, domain).getSubjectCn();
        } catch (Exception e) {
            issuerCn = null;
        }
        LambdaQueryWrapper<CaCert> qw = new LambdaQueryWrapper<CaCert>()
                .eq(CaCert::getCompanyUscc, companyUscc)
                .in(CaCert::getStatus, "REVOKED", "FROZEN")
                .notIn(CaCert::getCertType, CaService.TYPE_ROOT, CaService.TYPE_SUB_CA);
        if (issuerCn != null && !issuerCn.isBlank()) {
            qw.eq(CaCert::getIssuerCn, issuerCn);
        } else {
            // CA 尚未建立时退回系统维度，保证管理页仍能列出历史吊销记录
            qw.eq(CaCert::getSystemName, domain);
        }
        qw.orderByDesc(CaCert::getRevokedAt);
        return certMapper.selectList(qw);
    }

    /**
     * 吊销记录分页查询（管理页）：口径与 {@link #revokedList(String, String)} 一致
     * （本域、本系统 REVOKED/FROZEN、排除 ROOT/SUB_CA），另支持 关键字（CN/序列号）/状态/吊销原因 过滤。
     */
    public Page<CertVO> recordsPage(String companyUscc, String systemName, String keyword, String status, String reason,
                                    long pageNo, long pageSize) {
        LambdaQueryWrapper<CaCert> qw = new LambdaQueryWrapper<CaCert>()
                .eq(CaCert::getCompanyUscc, companyUscc)
                .eq(CaCert::getSystemName, systemName)
                .in(CaCert::getStatus, "REVOKED", "FROZEN")
                .notIn(CaCert::getCertType, CaService.TYPE_ROOT, CaService.TYPE_SUB_CA);
        if (status != null && !status.isBlank()) {
            qw.eq(CaCert::getStatus, status.trim());
        }
        if (reason != null && !reason.isBlank()) {
            qw.eq(CaCert::getRevokeReason, reason.trim());
        }
        if (keyword != null && !keyword.isBlank()) {
            String kw = keyword.trim();
            qw.and(w -> w.like(CaCert::getSubjectCn, kw).or().like(CaCert::getSerialHex, kw));
        }
        qw.orderByDesc(CaCert::getRevokedAt);
        return (Page<CertVO>) certMapper.selectPage(new Page<>(pageNo, pageSize), qw).convert(CertVO::from);
    }

    /**
     * 判重发布入口（公司+系统版）：以该系统 SUB_CA（signingCert(companyUscc, systemName)）签名，落到该系统 CRL 域
     */
    public synchronized CrlInfo publishIfNeeded(String companyUscc, String systemName) {
        // CRL 域跟随签发 CA：业务系统没自己的 SUB_CA 时归一到该 CA 的宿主系统，避免同一 CA 发出多份 CRL
        String domain = caService.subCaHostSystem(companyUscc, systemName);
        List<CaCert> revoked = revokedList(companyUscc, domain);
        String fingerprint = fingerprintOf(revoked);
        // 编程式事务：@Scheduled 与类内自调用不走注解代理，SELECT ... FOR UPDATE 的行锁必须显式事务包住
        // "读指纹→重签→回写"全程，否则语句结束即释放行锁、判重失效
        return transactionTemplate.execute(status -> doPublish(companyUscc, domain, revoked, fingerprint));
    }

    /**
     * 只读视图：取「已发布」的 CRL 现状（不签发、不解密 SUB_CA 私钥、不推进 CRLNumber）。
     * 管理端查看页只应展示现状；重签/续期由下载端点与每日定时任务负责——否则一次查看
     * 就会解私钥、改状态行，KEK 一旦不匹配连吊销列表页都打不开（2026-11-15 现场）。
     * 从未发布过 / 文件缺失时返回空 PEM，由调用方决定提示「请先下载或等待定时发布」。
     */
    public CrlInfo currentInfo(String companyUscc, String systemName, int entries) {
        // 与发布口径一致：CRL 现状按签发 CA 的宿主系统取
        String domain = caService.subCaHostSystem(companyUscc, systemName);
        String issuerCn = CertUtil.subjectCn(caService.signingCert(companyUscc, domain));
        CrlState state = crlStateMapper.selectByCompanyAndSystem(companyUscc, domain);
        if (state == null || state.getCrlNumber() == null || state.getCrlNumber() <= 0) {
            return new CrlInfo("", null, null, 0, issuerCn, 0L, null);
        }
        Path f = currentPemFile(companyUscc, domain);
        if (!Files.exists(f)) {
            return new CrlInfo("", state.getThisUpdate(), state.getNextUpdate(), entries,
                    issuerCn, state.getCrlNumber(), null);
        }
        try {
            return new CrlInfo(Files.readString(f, StandardCharsets.UTF_8), state.getThisUpdate(),
                    state.getNextUpdate(), entries, issuerCn, state.getCrlNumber(), null);
        } catch (IOException e) {
            log.warn("[CRL][{}][{}] 已发布 CRL 回读失败（只读视图返回空 PEM）: {}", companyUscc, systemName, e.getMessage());
            return new CrlInfo("", state.getThisUpdate(), state.getNextUpdate(), entries,
                    issuerCn, state.getCrlNumber(), null);
        }
    }

    /**
     * 每日定时发布：遍历 default + 全部 ACTIVE 公司，公司下每个系统逐一主动续发/补发，
     * 把「吊销生效 → CRL 可见」窗口从"下次有人拉"收敛到至多下个调度点。
     * SUSPENDED/CLOSED 公司不进定时续发名单（其 CRL 由公开 GET 按需判重复用/续签，历史证书仍可验证）。
     */
    @Scheduled(cron = "${csssl.crl-refresh-cron:0 0 3 * * ?}")
    public void dailyRefresh() {
        for (String companyUscc : refreshTargets()) {
            List<String> systems = caSystemService.listSystemNames(companyUscc);
            if (systems.isEmpty()) {
                // 公司无系统行时回落到首个系统名（与公司兜底签发口径一致），保证历史 CRL 仍可续发
                try {
                    systems = List.of(caSystemService.firstSystemName(companyUscc));
                } catch (Exception e) {
                    log.warn("[CRL][{}] 无可用系统，跳过定时发布: {}", companyUscc, e.getMessage());
                    continue;
                }
            }
            // 多系统共用一张 SUB_CA 时只发布一份 CRL：按 CA 宿主系统去重
            LinkedHashSet<String> domains = new LinkedHashSet<>();
            for (String systemName : systems) {
                domains.add(caService.subCaHostSystem(companyUscc, systemName));
            }
            for (String systemName : domains) {
                try {
                    CrlInfo info = publishIfNeeded(companyUscc, systemName);
                    log.info("[CRL][{}][{}] 定时发布检查完成：条目数={}, CRLNumber={}, nextUpdate={}",
                            companyUscc, systemName, info.entries(), info.crlNumber(), info.nextUpdate());
                } catch (Exception e) {
                    log.warn("[CRL][{}][{}] 定时发布失败（SUB_CA 离线或签发异常，待解封窗口处理）: {}",
                            companyUscc, systemName, e.getMessage());
                }
            }
        }
    }

    /**
     * 定时发布目标：遍历全部 ACTIVE 公司逐一主动续发/补发；
     * SUSPENDED/CLOSED 公司不进定时续发名单（其 CRL 由公开 GET 按需判重复用/续签，历史证书仍可验证）。
     */
    private List<String> refreshTargets() {
        List<String> keys = new ArrayList<>();
        try {
            for (CaCompany company : companyService.list()) {
                if (CompanyStatusEnum.ACTIVE.is(company.getStatus())) {
                    keys.add(company.getUscc());
                }
            }
        } catch (Exception e) {
            log.warn("[CRL] 公司清单读取失败，本轮跳过定时发布: {}", e.getMessage());
        }
        return keys;
    }

    /**
     * 生成该系统域增量 CRL：自该域最近全量发布以来新增的吊销/挂起条目；无全量基础时返回空增量
     */
    public synchronized DeltaCrlInfo buildDeltaCrl(String companyUscc, String systemName) {
        String domain = caService.subCaHostSystem(companyUscc, systemName);
        CrlState state = crlStateMapper.selectByCompanyAndSystem(companyUscc, domain);
        long baseNumber = state == null || state.getCrlNumber() == null ? 0L : state.getCrlNumber();
        if (state == null || baseNumber == 0 || state.getThisUpdate() == null) {
            log.info("[CRL][{}][{}] 增量生成跳过：尚无全量 CRL 基础（先生成全量）", companyUscc, domain);
            return new DeltaCrlInfo("", null, null, 0, 0, 0);
        }
        LocalDateTime base = state.getThisUpdate();
        List<CaCert> added = revokedList(companyUscc, domain).stream()
                .filter(c -> c.getRevokedAt() != null && c.getRevokedAt().isAfter(base))
                .toList();
        // 增量编号瞬态：基础全量编号+1；不写回状态行（全量编号只由 publishIfNeeded 推进）
        long number = baseNumber + 1;
        X509Certificate caCert = caService.signingCert(companyUscc, domain);
        PrivateKey caKey = caService.signingKey(companyUscc, domain);
        X509CRL crl = CertUtil.buildDeltaCrl(caCert, caKey, toEntries(added), number,
                baseNumber, DELTA_CRL_NEXT_UPDATE_DAYS);
        DeltaCrlInfo info = new DeltaCrlInfo(PemUtil.crlToPem(crl), toLocal(crl.getThisUpdate()),
                toLocal(crl.getNextUpdate()), added.size(), number, baseNumber);
        log.info("[CRL][{}][{}] 增量生成完成，新增条目数={}, CRLNumber={}, 基础全量={}", companyUscc, domain, added.size(), number, baseNumber);
        return info;
    }

    /**
     * 行锁事务内发布决策：判重复用 or 重签推进（本公司域独立状态行/独立文件/独立签名CA）
     */
    private CrlInfo doPublish(String companyUscc, String systemName, List<CaCert> revoked, String fingerprint) {
        CrlState state = ensureStateRowLocked(companyUscc, systemName);
        long current = state.getCrlNumber() == null ? 0L : state.getCrlNumber();
        boolean reusable = current > 0
                && fingerprint.equals(state.getFingerprint())
                && state.getNextUpdate() != null
                && state.getNextUpdate().isAfter(LocalDateTime.now().plusDays(REPUBLISH_AHEAD_DAYS));
        if (reusable) {
            CrlInfo reuse = readCurrentPem(companyUscc, systemName, state, revoked.size(), current);
            if (reuse != null) {
                return reuse;
            }
        }
        long number = current + 1;
        X509Certificate caCert = caService.signingCert(companyUscc, systemName);
        PrivateKey caKey = caService.signingKey(companyUscc, systemName);
        X509CRL crl = CertUtil.buildCrl(caCert, caKey, toEntries(revoked), number, FULL_CRL_NEXT_UPDATE_DAYS);
        String pem = PemUtil.crlToPem(crl);
        writeCurrentPem(companyUscc, systemName, pem);
        LocalDateTime thisUpdate = toLocal(crl.getThisUpdate());
        LocalDateTime nextUpdate = toLocal(crl.getNextUpdate());
        state.setCrlNumber(number);
        state.setFingerprint(fingerprint);
        state.setThisUpdate(thisUpdate);
        state.setNextUpdate(nextUpdate);
        state.setDeltaBaseNumber(number);
        crlStateMapper.updateById(state);
        log.info("[CRL][{}][{}] 全量重签发布：条目数={}, CRLNumber={}, thisUpdate={}, nextUpdate={}, 指纹={}",
                companyUscc, systemName, revoked.size(), number, thisUpdate, nextUpdate, fingerprint.substring(0, 8));
        return new CrlInfo(pem, thisUpdate, nextUpdate, revoked.size(),
                CertUtil.subjectCn(caCert), number, null);
    }

    /**
     * 获取该公司+系统状态行（FOR UPDATE 行锁）；首启补建本 (公司,系统) 行。
     * ssl_crl_state.id 无 AUTO_INCREMENT（存量 DDL），新行按 max(id)+1 显式生成；
     * 并发首建撞 (company_uscc, system_name)/id 唯一约束时重取行锁（过渡期靠行锁+重试兜底）。
     */
    private CrlState ensureStateRowLocked(String companyUscc, String systemName) {
        CrlState state = crlStateMapper.selectForUpdate(companyUscc, systemName);
        if (state != null) {
            return state;
        }
        for (int attempt = 0; attempt < 3; attempt++) {
            state = new CrlState();
            state.setId(nextRowId());
            state.setCompanyUscc(companyUscc);
            state.setSystemName(systemName);
            try {
                crlStateMapper.insert(state);
                return state;
            } catch (DuplicateKeyException e) {
                // 并发首启：另一事务已建本 (公司,系统) 行（唯一键冲突）或占用了同一 id；
                // 锁定读在 RR 隔离级别下仍读最新已提交版本，本行存在即直接重取，否则重算 id 再试
                CrlState existing = crlStateMapper.selectForUpdate(companyUscc, systemName);
                if (existing != null) {
                    return existing;
                }
            }
        }
        throw new IllegalStateException("CRL 状态行创建失败（companyUscc=" + companyUscc
                + ", systemName=" + systemName + "），请检查 ssl_crl_state 表约束与并发发布日志");
    }

    /**
     * 新状态行 id：max(id)+1；空表回落历史约定 id=1（default 存量行）
     */
    private long nextRowId() {
        CrlState top = crlStateMapper.selectTopByIdDesc();
        return top == null || top.getId() == null ? CrlState.SINGLE_ROW_ID : top.getId() + 1;
    }

    /**
     * 回读已发布 CRL（指纹未变即复用，不重签）；文件缺失/读失败返回 null 降级重签
     */
    private CrlInfo readCurrentPem(String companyUscc, String systemName, CrlState state, int entries, long crlNumber) {
        try {
            Path f = currentPemFile(companyUscc, systemName);
            if (!Files.exists(f)) {
                return null;
            }
            return new CrlInfo(Files.readString(f, StandardCharsets.UTF_8),
                    state.getThisUpdate(), state.getNextUpdate(), entries,
                    CertUtil.subjectCn(caService.signingCert(companyUscc, systemName)), crlNumber, null);
        } catch (Exception e) {
            log.warn("[CRL][{}][{}] 已发布 CRL 回读失败，降级重签: {}", companyUscc, systemName, e.getMessage());
            return null;
        }
    }

    /**
     * CRL 文件路径：store-dir/companies/{companyUscc}/systems/{systemName}/crl/current.pem
     */
    private Path currentPemFile(String companyUscc, String systemName) {
        return companyVaults.companyStoreDir(companyUscc)
                .resolve("systems").resolve(sanitize(systemName)).resolve("crl").resolve("current.pem");
    }

    /**
     * 已发布 CRL 落盘：临时文件 + 原子移动，杜绝并发下载端点读到半写 PEM
     */
    private void writeCurrentPem(String companyUscc, String systemName, String pem) {
        try {
            Path f = currentPemFile(companyUscc, systemName);
            Files.createDirectories(f.getParent());
            Path tmp = f.resolveSibling("current.pem.tmp");
            Files.writeString(tmp, pem, StandardCharsets.UTF_8);
            Files.move(tmp, f, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
        } catch (IOException e) {
            throw new IllegalStateException("CRL 落盘失败: " + e.getMessage(), e);
        }
    }

    private List<CertUtil.CrlEntry> toEntries(List<CaCert> revoked) {
        List<CertUtil.CrlEntry> entries = new ArrayList<>();
        for (CaCert c : revoked) {
            Date revokedAt = c.getRevokedAt() == null ? new Date()
                    : Date.from(c.getRevokedAt().atZone(ZoneId.systemDefault()).toInstant());
            entries.add(new CertUtil.CrlEntry(c.getSerialHex(), revokedAt,
                    CertUtil.crlReasonCode(c.getRevokeReason())));
        }
        return entries;
    }

    /**
     * CRL 详情（PEM + 生效/下次更新时间 + 条目数 + 签发者 + CRLNumber + 增量基础编号）
     */
    public record CrlInfo(String pem, LocalDateTime thisUpdate, LocalDateTime nextUpdate,
                          int entries, String issuerCn, long crlNumber, Long deltaBase) {
    }

    /**
     * 增量 CRL 详情（PEM + 更新时间 + 条目数 + 增量编号 + 基础全量编号）
     */
    public record DeltaCrlInfo(String pem, LocalDateTime thisUpdate, LocalDateTime nextUpdate,
                               int entries, long crlNumber, long baseCrlNumber) {
    }
}
