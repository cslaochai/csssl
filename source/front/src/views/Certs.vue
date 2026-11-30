<template>
  <div>
    <!-- 概览条：固定展示现存证书总量，不随公司筛选变化 -->
    <div class="stat-strip">
      <button
          v-for="s in statCards"
          :key="s.key"
          :class="[`tone-${s.tone}`, {active: isStatActive(s)}]"
          class="stat-item"
          type="button"
          @click="applyStat(s)"
      >
        <span class="stat-label">{{ s.label }}</span>
        <span class="stat-num">{{ s.value ?? '—' }}</span>
      </button>
    </div>

    <!-- 查询卡 -->
    <el-card ref="queryCardRef" class="query-card" shadow="never">
      <div class="query-wrap">
        <el-form :model="query" inline>
          <el-form-item label="所属公司">
            <el-select v-model="query.companyUscc" clearable filterable placeholder="全部" style="width: 210px"
                       @change="handleSearch">
              <el-option
                  v-for="c in companyOptions"
                  :key="c.uscc"
                  :label="(c.companyName || c.uscc) + (c.orgType === 'EXTERNAL' ? '（外部机构）' : '')"
                  :value="c.uscc"
              />
            </el-select>
          </el-form-item>
          <el-form-item label="证书类型">
            <el-select v-model="query.certType" clearable placeholder="全部" style="width: 170px"
                       @change="handleSearch">
              <el-option label="根CA" value="ROOT"/>
              <el-option label="二级CA" value="SUB_CA"/>
              <el-option label="服务端（系统/前置机）" value="SERVER"/>
              <el-option label="客户端（人员签名）" value="CLIENT"/>
            </el-select>
          </el-form-item>
          <el-form-item label="状态">
            <el-select v-model="query.status" clearable placeholder="全部" style="width: 110px"
                       @change="onStatusChange">
              <el-option label="有效" value="VALID"/>
              <el-option label="已吊销" value="REVOKED"/>
              <el-option label="已挂起" value="FROZEN"/>
              <el-option label="已过期" value="EXPIRED"/>
            </el-select>
          </el-form-item>
          <el-form-item label="关键字">
            <el-input
                v-model="query.keyword"
                clearable
                placeholder="主体CN / 序列号"
                style="width: 200px"
                @clear="handleSearch"
                @keyup.enter="handleSearch"
            />
          </el-form-item>
          <el-form-item>
            <el-button :icon="Search" type="primary" @click="handleSearch">搜索</el-button>
            <el-button :icon="Refresh" @click="handleReset">重置</el-button>
          </el-form-item>
        </el-form>
        <div class="query-actions">
          <el-button :icon="EditPen" @click="goApply">证书申请</el-button>
          <el-tag v-if="query.expiringDays" closable type="warning" @close="clearExpiring">30天内到期</el-tag>
        </div>
      </div>
    </el-card>

    <!-- 表格卡：所属单位 / 名称（主体）/ 类型 / 状态 / 到期 / 序列号，一行一张证书 -->
    <el-card class="table-card" shadow="never">
      <el-table v-loading="loading" :data="rows" :max-height="tableMaxHeight" stripe style="width: 100%">
        <el-table-column label="所属公司" min-width="175" show-overflow-tooltip>
          <template #default="{ row }">
            <div class="cell-main">{{ row.companyName || row.ownerName || row.companyUscc || '—' }}</div>
            <div class="cell-sub">{{ row.certSource === 'IMPORTED' ? '外部导入（对端证书）' : '本院签发' }}</div>
          </template>
        </el-table-column>
        <el-table-column label="证书名称（主体）" min-width="250">
          <template #default="{ row }">
            <div class="cell-main">{{ row.subjectCn }}</div>
            <div :title="row.san ? 'SAN ' + row.san : (row.description || '')" class="cell-sub subject-sub">
              <span v-if="row.san" class="san-inline">SAN {{ row.san }}</span>
              <span v-else>{{ row.description || '—' }}</span>
            </div>
          </template>
        </el-table-column>
        <el-table-column label="类型" width="90">
          <template #default="{ row }">
            <el-tag :type="typeTag(row.certType)" size="small">{{ typeText(row.certType) }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="状态" width="96">
          <template #default="{ row }">
            <el-tag :type="statusTag(row.status)" size="small">{{ statusText(row.status) }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="到期" width="190">
          <template #default="{ row }">
            <div class="cell-main">{{ dateOnly(row.validTo) }}</div>
            <div :class="expiryClass(row)" class="cell-sub">{{ expiryText(row) }}</div>
          </template>
        </el-table-column>
        <el-table-column class-name="cell-mono" label="序列号" width="150">
          <template #default="{ row }">
            <el-tooltip :content="row.serialHex" placement="top">{{ shortSerial(row.serialHex) }}</el-tooltip>
          </template>
        </el-table-column>
        <el-table-column align="right" fixed="right" label="操作" width="200">
          <template #default="{ row }">
            <el-button
                v-for="a in visibleRowActions(row)"
                :key="a.label"
                :type="a.type || 'primary'"
                link
                size="small"
                @click="a.run()"
            >{{ a.label }}
            </el-button>
            <el-dropdown v-if="moreRowActions(row).length" trigger="click" @command="cmd => cmd.run()">
              <el-button link size="small" type="primary">
                更多
                <el-icon class="el-icon--right">
                  <ArrowDown/>
                </el-icon>
              </el-button>
              <template #dropdown>
                <el-dropdown-menu>
                  <el-dropdown-item
                      v-for="a in moreRowActions(row)"
                      :key="a.label"
                      :command="a"
                  >{{ a.label }}
                  </el-dropdown-item>
                </el-dropdown-menu>
              </template>
            </el-dropdown>
          </template>
        </el-table-column>
      </el-table>
      <div v-if="!loading && !rows.length" class="empty-tip">
        <div>{{ emptyText }}</div>
        <el-button v-if="showApplyGuide" class="empty-apply" link type="primary" @click="goApply">
          去提交证书申请
        </el-button>
      </div>
      <div ref="footerRef" class="list-footer">
        <el-pagination
            v-model:current-page="query.pageNo"
            v-model:page-size="query.pageSize"
            :page-sizes="PAGE_SIZES"
            :total="total"
            layout="total, sizes, prev, pager, next, jumper"
            @size-change="handleSizeChange"
            @current-change="handleCurrentChange"
        />
      </div>
    </el-card>

    <!-- 挂起（发起操作单，待他人审批后执行） -->
    <el-dialog v-model="suspendVisible" :close-on-click-modal="false" title="发起挂起操作单（GM/T 0034 §12.6，可解除）"
               width="460px">
      <p style="margin-bottom: 12px">
        为证书 <b>{{ suspendTarget?.subjectCn }}</b> 发起挂起申请。提交后生成待审批操作单，
        由持审批权限的其他人员批准后才实际执行（挂起期间进 CRL certificateHold、OCSP 返回 on-hold）。
      </p>
      <el-form label-width="90px">
        <el-form-item label="原因">
          <el-select v-model="suspendReason" style="width: 100%">
            <el-option label="证书挂起（默认）" value="CERTIFICATE_HOLD"/>
            <el-option label="人员离职/待定" value="AFFILIATION_CHANGED"/>
            <el-option label="设备临时停用" value="CESSATION_OF_OPERATION"/>
          </el-select>
        </el-form-item>
        <el-form-item label="审批人" required>
          <el-select v-model="opAssignee" placeholder="从流程节点筛选出的审批人中选择" style="width: 100%">
            <el-option v-for="u in opAssigneeOptions" :key="u.id"
                       :label="`${u.realName}（${u.roleName || u.roleCode || '—'}）`" :value="u.id"/>
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="suspendVisible = false">取消</el-button>
          <el-button :loading="submitting" type="warning" @click="onSuspendConfirm">提交审批</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 更新 / 重签（发起操作单，待他人审批后执行） -->
    <el-dialog v-model="renewVisible"
               :close-on-click-modal="false"
               :title="renewAction === 'renew' ? '发起证书更新操作单（GM/T 0034 §12.2）' : '发起密钥更新操作单（rekey，GM/T 0034 §12.2）'" width="500px">
      <p style="margin-bottom: 12px">
        {{
          renewAction === 'renew'
              ? `为证书 ${renewTarget?.subjectCn} 发起更新申请：批准后原证书吊销（SUPERSEDED），以其公钥重签新证书（私钥仍由持有方自持）。`
              : `为证书 ${renewTarget?.subjectCn} 发起重签申请：批准后原证书吊销（SUPERSEDED），由 CA 生成新密钥对重签（仅限 CA 侧代持私钥的历史证书）。`
        }}
        提交后生成待审批操作单，由持审批权限的其他人员批准后才实际执行。
      </p>
      <el-form label-width="110px">
        <el-form-item label="新有效期(天)">
          <el-input-number v-model="renewDays" :max="36500" :min="1"/>
        </el-form-item>
        <el-form-item label="审批人" required>
          <el-select v-model="opAssignee" placeholder="从流程节点筛选出的审批人中选择" style="width: 100%">
            <el-option v-for="u in opAssigneeOptions" :key="u.id"
                       :label="`${u.realName}（${u.roleName || u.roleCode || '—'}）`" :value="u.id"/>
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="renewVisible = false">取消</el-button>
          <el-button :loading="submitting" type="primary" @click="onRenewConfirm">提交审批</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 导出 PKCS#12 -->
    <el-dialog v-model="p12Visible" :close-on-click-modal="false" title="导出 PKCS#12（软件证书，PBE 口令加密）"
               width="460px">
      <p style="margin-bottom: 12px">
        导出 <b>{{ p12Target?.subjectCn }}</b> 的证书链（叶子+二级CA+根）与私钥为 .p12 文件，
        安装到浏览器/业务系统/中间件时输入此口令。私钥由 CA 侧持有方可导出。
      </p>
      <el-form label-width="90px">
        <el-form-item label="口令" required>
          <el-input v-model="p12Password" placeholder="至少4位，请妥善保管" show-password type="password"/>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="p12Visible = false">取消</el-button>
          <el-button :loading="submitting" type="primary" @click="onExportP12">导出</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 吊销（发起操作单，待他人审批后执行） -->
    <el-dialog v-model="revokeVisible" :close-on-click-modal="false" title="发起吊销操作单" width="460px">
      <p style="margin-bottom: 12px">
        为证书 <b>{{ revokeTarget?.subjectCn }}</b> 发起吊销申请。提交后生成待审批操作单，
        由持审批权限的其他人员批准后才实际执行（吊销后立即失效并进入 CRL）。
      </p>
      <el-form label-width="90px">
        <el-form-item label="吊销原因">
          <el-select v-model="revokeReason" style="width: 100%">
            <el-option label="密钥泄露" value="KEY_COMPROMISE"/>
            <el-option label="CA泄露" value="CA_COMPROMISE"/>
            <el-option label="隶属关系变更" value="AFFILIATION_CHANGED"/>
            <el-option label="被新证书替代" value="SUPERSEDED"/>
            <el-option label="停止运营" value="CESSATION_OF_OPERATION"/>
            <el-option label="证书挂起" value="CERTIFICATE_HOLD"/>
            <el-option label="权限撤销" value="PRIVILEGE_WITHDRAWN"/>
            <el-option label="未指定" value="UNSPECIFIED"/>
          </el-select>
        </el-form-item>
        <el-form-item label="审批人" required>
          <el-select v-model="opAssignee" placeholder="从流程节点筛选出的审批人中选择" style="width: 100%">
            <el-option v-for="u in opAssigneeOptions" :key="u.id"
                       :label="`${u.realName}（${u.roleName || u.roleCode || '—'}）`" :value="u.id"/>
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="revokeVisible = false">取消</el-button>
          <el-button :loading="submitting" type="danger" @click="onRevokeConfirm">提交审批</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 解除挂起（发起操作单，待他人审批后执行） -->
    <el-dialog v-model="unsuspendVisible" :close-on-click-modal="false" title="发起解除挂起操作单"
               width="460px">
      <p style="margin-bottom: 12px">
        为证书 <b>{{ unsuspendTarget?.subjectCn }}</b> 发起解除挂起申请。提交后生成待审批操作单，
        由持审批权限的其他人员批准后才实际恢复为有效状态（并从 CRL 移除挂起条目）。
      </p>
      <el-form label-width="90px">
        <el-form-item label="审批人" required>
          <el-select v-model="opAssignee" placeholder="从流程节点筛选出的审批人中选择" style="width: 100%">
            <el-option v-for="u in opAssigneeOptions" :key="u.id"
                       :label="`${u.realName}（${u.roleName || u.roleCode || '—'}）`" :value="u.id"/>
          </el-select>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="unsuspendVisible = false">取消</el-button>
          <el-button :loading="submitting" type="primary" @click="onUnsuspendConfirm">提交审批</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 证书详情：居中弹窗，两列排布；长字段（序列号/有效期/SAN/PEM）单独占整行 -->
    <el-dialog v-model="detailVisible" :close-on-click-modal="false" title="证书详情" top="5vh" width="980px"
               style="max-width: 94vw">
      <div class="cert-detail-body">
        <el-descriptions :column="2" border size="small" label-width="136px">
          <el-descriptions-item label="主体CN">{{ detail?.subjectCn }}</el-descriptions-item>
          <el-descriptions-item label="类型">{{ detail ? typeText(detail.certType) : '' }}</el-descriptions-item>
          <el-descriptions-item label="状态">{{ detail ? statusText(detail.status) : '' }}</el-descriptions-item>
          <el-descriptions-item label="所属公司">{{ detail?.companyName || detail?.ownerName || detail?.companyUscc || '—' }}
          </el-descriptions-item>
          <el-descriptions-item label="证书来源">{{
              detail?.certSource === 'IMPORTED' ? '外部导入（对端证书，仅作信任锚）' : '本院签发'
            }}
          </el-descriptions-item>
          <el-descriptions-item label="颁发CA">{{ detail?.issuerCn }}</el-descriptions-item>
          <el-descriptions-item label="算法">{{ detail?.algorithm }}</el-descriptions-item>
          <el-descriptions-item v-if="showEmployeeNo" label="员工编号">
            <span class="mono-wrap">{{ detail?.employeeNo || '—' }}</span>
          </el-descriptions-item>
          <el-descriptions-item label="有效期" :span="2">{{ detail?.validFrom }} ~ {{ detail?.validTo }}
          </el-descriptions-item>
          <el-descriptions-item label="序列号" :span="2">
            <span class="mono-wrap">{{ detail?.serialHex }}</span>
          </el-descriptions-item>
          <!-- SAN 是主机名校验口径：服务端通信证书才看，人员数字签名证书不展示 -->
          <el-descriptions-item v-if="showSan" label="SAN（适用地址）" :span="2">
            {{ detail?.san || '无（该证书不做主机名校验）' }}
          </el-descriptions-item>
          <el-descriptions-item v-if="detail?.revokedAt" label="吊销时间/原因" :span="2">
            {{ detail?.revokedAt }}（{{ detail?.revokeReason }}）
          </el-descriptions-item>
          <el-descriptions-item label="签发人">{{ detail?.createdByName || '系统' }}</el-descriptions-item>
          <el-descriptions-item label="用途说明">{{ detail?.description || '无' }}</el-descriptions-item>
        </el-descriptions>

        <div v-if="detail?.certPem" class="cert-pem-block">
          <div class="cert-pem-head">
            <span>证书（PEM）</span>
            <el-button link size="small" type="primary" @click="copyCertPem">复制证书</el-button>
          </div>
          <pre class="cert-pem-body">{{ detail.certPem }}</pre>
        </div>
      </div>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="detailVisible = false">关闭</el-button>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import {computed, onMounted, reactive, ref} from 'vue'
import {ElMessage} from 'element-plus'
import {ArrowDown, EditPen, Refresh, Search} from '@element-plus/icons-vue'
import {useRouter} from 'vue-router'
import {
  downloadCertPem,
  downloadCertZip,
  downloadKeyPem,
  exportCertP12,
  getCert,
  listCompaniesCached,
  listFlowCandidates,
  pageCerts,
  submitCertOp
} from '@/api/system'
import {downloadBlob, downloadText} from '@/lib/download'
import {hasPerm, permReady} from '@/lib/perm'
import {DEFAULT_PAGE_SIZE, PAGE_SIZES, toTotal} from '@/lib/pagination'
import {useTableMaxHeight} from '@/lib/useTableMaxHeight'

// 按钮权限点与后端接口校验一一对应；旧会话（无权限缓存）回退角色判断，服务端仍强校验
const role = localStorage.getItem('role') || ''
const permLoaded = permReady()
const router = useRouter()
const canDownloadCert = permLoaded ? hasPerm('cert:download') : role === 'OPERATOR'
const canDownloadKey = permLoaded ? hasPerm('cert:key:download') : role === 'KEY_ADMIN'

// 本页是台账不是发证入口：直发已删除，发证只剩 RA 证书申请与二级CA重建申请
const companyOptions = ref([])
// 统计固定为全库口径，不随公司筛选变化
const stats = ref({total: null, valid: null, expiring: null, revoked: null, expired: null})

const loading = ref(false)
const rows = ref([])
const total = ref(0)
const query = reactive({
  pageNo: 1,
  pageSize: DEFAULT_PAGE_SIZE,
  companyUscc: '',
  certType: '',
  status: '',
  expiringDays: null,
  keyword: ''
})

// 两卡式列表页：表格只设最大高度，超高内部滚动
const {queryCardRef, footerRef, tableMaxHeight} = useTableMaxHeight()

const revokeVisible = ref(false)
const revokeTarget = ref(null)
const revokeReason = ref('KEY_COMPROMISE')
const suspendVisible = ref(false)
const suspendTarget = ref(null)
const suspendReason = ref('CERTIFICATE_HOLD')
const renewVisible = ref(false)
const renewAction = ref('renew')
const renewTarget = ref(null)
const renewDays = ref(365)
const unsuspendVisible = ref(false)
const unsuspendTarget = ref(null)
// 操作单提交时的审批人（流程首个审批节点候选，单选）
const opAssignee = ref(null)
const opAssigneeOptions = ref([])
const p12Visible = ref(false)
const p12Target = ref(null)
const p12Password = ref('')
const submitting = ref(false)
const detailVisible = ref(false)
const detail = ref(null)
// 工号（DN 的 OU）只对院内签发的叶子证书有意义；SAN 是主机名校验口径，人员数字签名证书不展示
const showEmployeeNo = computed(() => detail.value?.certSource !== 'IMPORTED'
    && ['CLIENT', 'SERVER'].includes(detail.value?.certType))
const showSan = computed(() => detail.value?.certType !== 'CLIENT'
    && (!!detail.value?.san || detail.value?.certType === 'SERVER'))

// 空态分两种：筛过条件是「没有匹配」，什么都没筛是「还没有证书」并给出办理入口
const hasFilter = computed(() => !!(query.companyUscc || query.keyword || query.status || query.certType || query.expiringDays))
const emptyText = computed(() => hasFilter.value
    ? '暂无匹配的证书，换个类型或清空筛选试试'
    : '还没有证书记录。人员签名证书（客户端）与系统/前置机通信证书（服务端）都要先在「证书申请」提交、审批通过后才签发，签出后就会出现在这里')
const showApplyGuide = computed(() => !hasFilter.value)

function goApply() {
  router.push('/applications')
}

function typeText(t) {
  return {SERVER: '服务端', CLIENT: '客户端', SUB_CA: '二级CA', ROOT: '根CA'}[t] || t
}

function typeTag(t) {
  return {SERVER: '', CLIENT: 'success', SUB_CA: 'warning', ROOT: 'danger'}[t] || ''
}

function statusText(s) {
  return {VALID: '有效', REVOKED: '已吊销', FROZEN: '已挂起', EXPIRED: '已过期'}[s] || s
}

function statusTag(s) {
  return {VALID: 'success', REVOKED: 'danger', FROZEN: 'warning', EXPIRED: 'info'}[s] || ''
}

function dateOnly(v) {
  return v ? String(v).slice(0, 10) : '—'
}

// 到期口径：列表只显示日期，副行给「剩 N 天 / 已过期 N 天」，30 天内转橙、过期转红
function daysLeft(validTo) {
  if (!validTo) return null
  const ts = new Date(String(validTo).replace(' ', 'T')).getTime()
  if (!Number.isFinite(ts)) return null
  return Math.ceil((ts - Date.now()) / 86400000)
}

function expiryText(row) {
  // 已吊销的证不再算"还剩多少天"，有效期对它已无意义，只标吊销日期
  if (row?.status === 'REVOKED') {
    const at = row.revokedAt ? dateOnly(row.revokedAt) : ''
    return at ? `已于 ${at} 吊销` : '已吊销'
  }
  const d = daysLeft(row?.validTo)
  if (d === null) return '—'
  if (d < 0) return `已过期 ${Math.abs(d)} 天`
  if (d === 0) return '今日到期'
  return `剩 ${d} 天`
}

function expiryClass(row) {
  if (row?.status === 'REVOKED') return 'text-quiet'
  const d = daysLeft(row?.validTo)
  if (d === null) return ''
  if (d < 0) return 'text-over'
  if (d <= 30) return 'text-soon'
  return 'text-quiet'
}

function shortSerial(s) {
  if (!s) return '—'
  return s.length > 16 ? `${s.slice(0, 16)}…` : s
}

// ===== 概览统计：固定全库口径，与公司筛选解耦 =====
const statCards = computed(() => [
  {key: 'total', label: '全部证书', value: stats.value?.total, tone: 'primary', status: '', days: null},
  {key: 'valid', label: '有效', value: stats.value?.valid, tone: 'success', status: 'VALID', days: null},
  {key: 'expiring', label: '30天内到期', value: stats.value?.expiring, tone: 'warning', status: '', days: 30},
  {key: 'revoked', label: '已吊销', value: stats.value?.revoked, tone: 'muted', status: 'REVOKED', days: null},
  {key: 'expired', label: '已过期', value: stats.value?.expired, tone: 'danger', status: 'EXPIRED', days: null}
])

// 统计卡只反映「列表当前在什么口径下」，不影响统计数字本身
function isStatActive(s) {
  if (query.expiringDays) return s.days === query.expiringDays
  return (query.status || '') === s.status
}

function applyStat(s) {
  query.pageNo = 1
  query.status = s.status
  query.expiringDays = s.days
  load()
}

function clearExpiring() {
  query.expiringDays = null
  handleSearch()
}

async function loadStats() {
  const base = {pageNo: 1, pageSize: 1}
  try {
    const [all, valid, expiring, revoked, expired] = await Promise.all([
      pageCerts({...base}),
      pageCerts({...base, status: 'VALID'}),
      pageCerts({...base, expiringDays: 30}),
      pageCerts({...base, status: 'REVOKED'}),
      pageCerts({...base, status: 'EXPIRED'})
    ])
    stats.value = {
      total: toTotal(all.data?.total),
      valid: toTotal(valid.data?.total),
      expiring: toTotal(expiring.data?.total),
      revoked: toTotal(revoked.data?.total),
      expired: toTotal(expired.data?.total)
    }
  } catch (e) {
    // 统计失败保留上一轮数字，不影响列表
  }
}

// ===== 列表 =====
async function load() {
  loading.value = true
  try {
    const res = await pageCerts({
      pageNo: query.pageNo,
      pageSize: query.pageSize,
      companyUscc: query.companyUscc || undefined,
      certType: query.certType || undefined,
      status: query.expiringDays ? undefined : (query.status || undefined),
      expiringDays: query.expiringDays || undefined,
      keyword: query.keyword || undefined
    })
    rows.value = res.data.records || []
    total.value = toTotal(res.data?.total)
  } catch (e) {
    // 错误提示已由拦截器统一处理
  } finally {
    loading.value = false
  }
}

function onStatusChange() {
  query.expiringDays = null
  handleSearch()
}

function handleSearch() {
  query.pageNo = 1
  load()
}

/** 默认落在第一个公司（列表顺序即公司建档顺序，本院在最前），避免一进来全库证书混排 */
function defaultCompanyUscc() {
  return companyOptions.value.length ? companyOptions.value[0].uscc : ''
}

function handleReset() {
  query.companyUscc = defaultCompanyUscc()
  query.certType = ''
  query.status = ''
  query.expiringDays = null
  query.keyword = ''
  query.pageNo = 1
  load()
}

function handleSizeChange(val) {
  query.pageSize = val
  query.pageNo = 1
  load()
}

function handleCurrentChange(val) {
  query.pageNo = val
  load()
}

// ===== 行内动作：可见 3 个，其余收进「更多」=====
const LEAF_TYPES = ['SERVER', 'CLIENT']
const ACTION_VISIBLE = 3

function certActions(row) {
  const isLeaf = LEAF_TYPES.includes(row.certType)
  const usable = row.status === 'VALID'
  const acts = [{label: '详情', run: () => onRowDetail(row)}]
  // 证书本体任何状态都可下载（历史验签、审计留档都要用）
  if (canDownloadCert) acts.push({label: '下载证书', run: () => onDownloadCert(row)})
  // 外部导入的对端证书：本院没有它的私钥，也无权签发/吊销/挂起，只留查看与下载
  if (row.certSource === 'IMPORTED') return acts
  // 导出 ZIP 是把证书交付业务系统「接着用」，只对仍在有效期内的终端证书有意义
  if (canDownloadCert && isLeaf && usable) acts.push({label: '导出ZIP', run: () => onDownloadZip(row)})
  // 私钥类动作只对 CA 侧落了私钥的证书开放（RA 签发的私钥由申请人自持，CA 无钥可下载）
  if (canDownloadKey && row.keyHeld && row.status !== 'REVOKED') {
    acts.push({label: '下载私钥', run: () => onDownloadKey(row)})
  }
  if (canDownloadKey && row.keyHeld && isLeaf && usable) {
    acts.push({label: '导出P12', run: () => openExportP12(row)})
  }
  // 生命周期动作只针对终端证书：根/二级CA 走「根CA管理」的封存与重建
  if (!isLeaf) return acts
  if (hasPerm('cert:suspend') && usable) {
    acts.push({label: '挂起', type: 'warning', run: () => openSuspend(row)})
  }
  if (hasPerm('cert:suspend') && row.status === 'FROZEN') {
    acts.push({label: '解除挂起', type: 'success', run: () => onUnsuspend(row)})
  }
  if (hasPerm('cert:renew') && ['VALID', 'FROZEN'].includes(row.status)) {
    acts.push({label: '更新', run: () => openRenew(row, 'renew')})
  }
  if (hasPerm('cert:rekey') && ['VALID', 'FROZEN'].includes(row.status) && row.keyHeld) {
    acts.push({label: '重签', run: () => openRenew(row, 'rekey')})
  }
  if (hasPerm('cert:revoke') && usable) {
    acts.push({label: '吊销', type: 'danger', run: () => onRevoke(row)})
  }
  return acts
}

function visibleRowActions(row) {
  return certActions(row).slice(0, ACTION_VISIBLE)
}

function moreRowActions(row) {
  return certActions(row).slice(ACTION_VISIBLE)
}

// ===== 详情（弹窗）=====
async function onRowDetail(row) {
  detail.value = row
  detailVisible.value = true
  // 列表行不带证书本体，详情接口补拉 certPem；失败时仍以列表字段兜底
  try {
    const res = await getCert(row.id)
    detail.value = res.data
  } catch (e) {
    // 忽略：详情字段已由列表行兜底
  }
}

async function copyCertPem() {
  const pem = detail.value?.certPem || ''
  try {
    await navigator.clipboard.writeText(pem)
    ElMessage.success('已复制证书 PEM')
  } catch (e) {
    ElMessage.warning('复制失败，请手动选中文本复制')
  }
}

// ===== 操作单 =====
function onRevoke(row) {
  revokeTarget.value = row
  revokeReason.value = 'KEY_COMPROMISE'
  loadOpCandidates()
  revokeVisible.value = true
}

function openSuspend(row) {
  suspendTarget.value = row
  suspendReason.value = 'CERTIFICATE_HOLD'
  loadOpCandidates()
  suspendVisible.value = true
}

// 操作单提交的审批人候选：由流程「证书操作单」首个审批节点的权限标识解析
function loadOpCandidates() {
  opAssignee.value = null
  opAssigneeOptions.value = []
  listFlowCandidates('certOpTicketFlow').then(res => {
    opAssigneeOptions.value = res.data || []
  }).catch(() => {
  })
}

function requireOpAssignee() {
  if (!opAssignee.value) {
    ElMessage.warning('请选择审批人（候选范围由流程节点配置决定）')
    return false
  }
  return true
}

async function onSuspendConfirm() {
  if (!requireOpAssignee()) return
  submitting.value = true
  try {
    const res = await submitCertOp({
      opType: 'SUSPEND',
      certId: suspendTarget.value.id,
      reason: suspendReason.value,
      assigneeUserId: opAssignee.value
    }, suspendTarget.value.companyUscc)
    ElMessage.success(`挂起操作单已提交（单号 ${res.data.opNo}），等待他人审批后执行`)
    suspendVisible.value = false
  } finally {
    submitting.value = false
  }
}

function onUnsuspend(row) {
  unsuspendTarget.value = row
  loadOpCandidates()
  unsuspendVisible.value = true
}

async function onUnsuspendConfirm() {
  if (!requireOpAssignee()) return
  submitting.value = true
  try {
    const res = await submitCertOp({
      opType: 'UNSUSPEND',
      certId: unsuspendTarget.value.id,
      assigneeUserId: opAssignee.value
    }, unsuspendTarget.value.companyUscc)
    ElMessage.success(`解除挂起操作单已提交（单号 ${res.data.opNo}），等待他人审批后执行`)
    unsuspendVisible.value = false
  } finally {
    submitting.value = false
  }
}

function openRenew(row, action) {
  renewTarget.value = row
  renewAction.value = action
  renewDays.value = Math.max(1, Math.round((new Date(row.validTo) - new Date(row.validFrom)) / 86400000)) || 365
  loadOpCandidates()
  renewVisible.value = true
}

async function onRenewConfirm() {
  if (!requireOpAssignee()) return
  submitting.value = true
  try {
    const opType = renewAction.value === 'renew' ? 'RENEW' : 'REKEY'
    const res = await submitCertOp({
      opType,
      certId: renewTarget.value.id,
      validityDays: renewDays.value,
      assigneeUserId: opAssignee.value
    }, renewTarget.value.companyUscc)
    ElMessage.success(`${opType === 'RENEW' ? '证书更新' : '密钥更新'}操作单已提交（单号 ${res.data.opNo}），等待他人审批后执行`)
    renewVisible.value = false
  } finally {
    submitting.value = false
  }
}

function openExportP12(row) {
  p12Target.value = row
  p12Password.value = ''
  p12Visible.value = true
}

async function onExportP12() {
  if (!p12Password.value || p12Password.value.length < 4) {
    ElMessage.warning('口令不能少于4位')
    return
  }
  submitting.value = true
  try {
    const blob = await exportCertP12(p12Target.value.id, p12Password.value)
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `cert-${p12Target.value.id}.p12`
    document.body.appendChild(a)
    a.click()
    document.body.removeChild(a)
    URL.revokeObjectURL(url)
    ElMessage.success('PKCS#12 已导出，口令请妥善保管')
    p12Visible.value = false
  } finally {
    submitting.value = false
  }
}

async function onRevokeConfirm() {
  if (!requireOpAssignee()) return
  submitting.value = true
  try {
    const res = await submitCertOp({
      opType: 'REVOKE',
      certId: revokeTarget.value.id,
      reason: revokeReason.value,
      assigneeUserId: opAssignee.value
    }, revokeTarget.value.companyUscc)
    ElMessage.success(`吊销操作单已提交（单号 ${res.data.opNo}），等待他人审批后执行`)
    revokeVisible.value = false
  } finally {
    submitting.value = false
  }
}

// ===== 下载 / 导出 =====
async function onDownloadCert(row) {
  const pem = await downloadCertPem(row.id)
  downloadText(pem, `${row.subjectCn}-cert.pem`)
  ElMessage.success('证书已下载')
}

// 导出 ZIP（不加密，内含证书链 PEM）：线下场景给 HIS 等外部系统「上传 zip 回填」用
async function onDownloadZip(row) {
  try {
    const blob = await downloadCertZip(row.id)
    downloadBlob(blob, `${row.subjectCn}-cert.zip`)
    ElMessage.success('证书压缩包已导出（未加密，内含证书链 PEM）')
  } catch (e) {
    // 错误由拦截器提示
  }
}

async function onDownloadKey(row) {
  try {
    const pem = await downloadKeyPem(row.id)
    downloadText(pem, `${row.subjectCn}-key.pem`)
    ElMessage.success('私钥已下载，请妥善保管')
  } catch (e) {
    // 开关关闭/无私钥等错误由拦截器提示
  }
}

onMounted(async () => {
  companyOptions.value = await listCompaniesCached()
  // 进页面默认看第一个公司的证书；顶部统计仍是全库口径，不随公司变
  query.companyUscc = defaultCompanyUscc()
  await load()
  loadStats()
})
</script>

<style scoped>
/* 概览条：固定全库口径，不随公司筛选变化 */
.stat-strip {
  display: grid;
  grid-template-columns: repeat(5, minmax(0, 1fr));
  gap: 10px;
  margin-bottom: 12px;
}

.stat-item {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 10px 14px;
  text-align: left;
  background: #fff;
  border: 1px solid var(--his-card-border);
  border-left: 3px solid var(--tone, var(--his-primary));
  border-radius: var(--his-radius);
  box-shadow: var(--his-shadow-sm);
  font-family: inherit;
  cursor: pointer;
  transition: box-shadow 0.2s ease, background-color 0.2s ease;
}

.stat-item:hover {
  box-shadow: var(--his-shadow-md);
}

.stat-item.active {
  background: #f4f9ff;
  box-shadow: var(--his-shadow-md);
}

.tone-primary {
  --tone: var(--his-primary);
}

.tone-success {
  --tone: #67c23a;
}

.tone-warning {
  --tone: #e6a23c;
}

.tone-muted {
  --tone: #94a3b8;
}

.tone-danger {
  --tone: #f56c6c;
}

.stat-label {
  font-size: 12px;
  color: #5b7893;
}

.stat-num {
  font-size: 24px;
  font-weight: 700;
  line-height: 1.15;
  color: var(--his-title);
  font-variant-numeric: tabular-nums;
}

/* 表格主体双行 */
.cell-main {
  color: #1f2d3d;
  line-height: 1.5;
}

.subject-sub {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

/* SAN 行：等宽小字，一眼能看出这张证适用哪些地址 */
.san-inline {
  font-family: Consolas, Menlo, monospace;
  color: #5b7893;
}

.text-soon {
  color: #e6a23c !important;
}

.text-over {
  color: #f56c6c !important;
}

.text-quiet {
  color: #94a3b8 !important;
}

.empty-apply {
  margin-top: 8px;
}

.mono-wrap {
  font-family: Consolas, Menlo, monospace;
  font-size: 12px;
  word-break: break-all;
}

.cert-detail-body {
  max-height: 68vh;
  overflow-y: auto;
  padding-right: 4px;
}

/* 详情两列口径：标签列固定宽度且不折行，长标签（SAN/吊销时间）也保持单行 */
.cert-detail-body :deep(.el-descriptions__label) {
  white-space: nowrap;
  font-weight: 500;
}

.cert-pem-block {
  margin-top: 16px;
}

.cert-pem-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 13px;
  font-weight: 600;
  color: var(--his-title);
}

.cert-pem-body {
  margin-top: 8px;
  max-height: 280px;
  overflow: auto;
  white-space: pre-wrap;
  word-break: break-all;
  background: #f7f9fb;
  border: 1px solid var(--his-card-border);
  border-radius: 6px;
  padding: 12px;
  font-family: Consolas, Menlo, monospace;
  font-size: 12px;
  line-height: 1.6;
  color: #1f2d3d;
}

@media (max-width: 1200px) {
  .stat-strip {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}
</style>
