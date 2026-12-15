<template>
  <div>
    <!-- 查询卡 -->
    <el-card ref="queryCardRef" class="query-card" shadow="never">
      <div class="query-wrap">
        <el-form :model="query" inline>
          <el-form-item label="关键字">
            <el-input
                v-model="query.keyword"
                clearable
                placeholder="模板编码/名称"
                style="width: 220px"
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
          <el-button v-perm="'template:create'" :icon="Plus" type="primary" @click="openCreate">新建模板</el-button>
        </div>
      </div>
    </el-card>

    <!-- 表格卡 -->
    <el-card class="table-card" shadow="never">
      <el-table v-loading="loading" :data="rows" :max-height="tableMaxHeight" stripe style="width: 100%">
        <el-table-column class-name="cell-mono" label="编码" prop="templateCode" width="130">
          <template #default="{ row }">
            <el-tag :type="row.builtin === 1 ? 'warning' : 'info'" size="small">{{ row.templateCode }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="名称" min-width="140" prop="templateName"/>
        <el-table-column label="归属" width="110">
          <template #default="{ row }">
            <el-tag v-if="!row.companyUscc" size="small" type="info">全局</el-tag>
            <el-tag v-else size="small" type="warning">{{ companyNames[row.companyUscc] || row.companyUscc }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="类型" width="100">
          <template #default="{ row }">{{ typeText(row.certType) }}</template>
        </el-table-column>
        <el-table-column label="业务用途" width="110">
          <template #default="{ row }">{{ usageText(row.certUsage) }}</template>
        </el-table-column>
        <el-table-column label="算法" prop="algorithm" width="90"/>
        <el-table-column label="有效期(天)" prop="validityDays" width="110"/>
        <el-table-column label="密钥用途（KeyUsage）" min-width="260" show-overflow-tooltip>
          <template #default="{ row }">{{ keyUsageText(row.keyUsage) }}</template>
        </el-table-column>
        <el-table-column label="扩展用途（EKU）" min-width="210" show-overflow-tooltip>
          <template #default="{ row }">{{ ekuText(row.extKeyUsage) }}</template>
        </el-table-column>
        <el-table-column label="策略OID" min-width="170" prop="policyOid" show-overflow-tooltip/>
        <el-table-column label="内置" width="70">
          <template #default="{ row }">{{ row.builtin === 1 ? '是' : '否' }}</template>
        </el-table-column>
        <el-table-column align="right" fixed="right" label="操作" width="180">
          <template #default="{ row }">
            <el-button link size="small" type="primary" @click="onRowDetail(row)">详情</el-button>
            <el-button v-perm="'template:update'" link size="small" type="primary" @click="openEdit(row)">编辑
            </el-button>
            <el-button v-perm="'template:delete'" :disabled="row.builtin === 1" link size="small" type="danger"
                       @click="onDelete(row)">删除
            </el-button>
          </template>
        </el-table-column>
      </el-table>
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

    <el-dialog v-model="dialogVisible" :close-on-click-modal="false" :title="editing ? '编辑模板' : '新建证书模板'"
               width="600px">
      <el-form :model="form" label-width="120px">
        <el-form-item label="模板编码" required>
          <el-input v-model="form.templateCode" :disabled="editing"
                    placeholder="如 SERVER_COMM / DOCTOR_SIGN / 自定义编码"/>
        </el-form-item>
        <el-form-item label="模板名称" required>
          <el-input v-model="form.templateName" placeholder="如 服务端通信证书"/>
        </el-form-item>
        <el-form-item v-if="!editing" label="归属">
          <el-radio-group v-model="form.companyScope">
            <el-radio-button value="GLOBAL">全局模板</el-radio-button>
            <el-radio-button value="ORG">指定公司</el-radio-button>
          </el-radio-group>
          <el-select
              v-if="form.companyScope === 'ORG'"
              v-model="form.companyUscc"
              placeholder="选择公司"
              style="width: 100%; margin-top: 8px"
          >
            <el-option
                v-for="o in companyOptions"
                :key="o.uscc"
                :label="o.companyName ? `${o.companyName}（${o.uscc}）` : o.uscc"
                :value="o.uscc"
            />
          </el-select>
        </el-form-item>
        <el-form-item label="证书类型" required>
          <el-radio-group v-model="form.certType">
            <el-radio-button value="SERVER">服务端</el-radio-button>
            <el-radio-button value="CLIENT">客户端</el-radio-button>
            <el-radio-button value="SUB_CA">二级CA</el-radio-button>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="业务用途">
          <el-select v-model="form.certUsage" clearable :disabled="form.certType === 'SUB_CA'"
                     placeholder="二级CA留空" style="width: 100%">
            <el-option label="人员签名（PERSON_SIGN）" value="PERSON_SIGN"/>
            <el-option label="设备通信（DEVICE_COMM）" value="DEVICE_COMM"/>
            <el-option label="服务端TLS（SERVER_TLS）" value="SERVER_TLS"/>
            <el-option label="其他（OTHER）" value="OTHER"/>
          </el-select>
        </el-form-item>
        <el-form-item label="算法" required>
          <el-radio-group v-model="form.algorithm">
            <el-radio-button value="SM2">SM2 国密</el-radio-button>
            <el-radio-button value="RSA2048">RSA 2048</el-radio-button>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="有效期(天)" required>
          <el-input-number v-model="form.validityDays" :max="36500" :min="1"/>
        </el-form-item>
        <el-form-item label="密钥用途（KeyUsage）" required>
          <el-select v-model="form.keyUsageList" multiple placeholder="选择密钥用途" style="width: 100%">
            <el-option v-for="u in KU_OPTIONS" :key="u.value" :label="u.label" :value="u.value"/>
          </el-select>
        </el-form-item>
        <el-form-item label="扩展用途（EKU，二级CA留空）">
          <el-select v-model="form.extKeyUsage" clearable filterable allow-create default-first-option
                     placeholder="扩展密钥用途" style="width: 100%">
            <el-option v-for="u in EKU_OPTIONS" :key="u.value" :label="u.label" :value="u.value"/>
          </el-select>
        </el-form-item>
        <el-form-item label="策略OID">
          <el-input v-model="form.policyOid" placeholder="如 1.2.156.112562.2.2.15（SM2签名证书策略）"/>
        </el-form-item>
        <el-form-item label="说明">
          <el-input v-model="form.description" :rows="2" type="textarea"/>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="dialogVisible = false">取消</el-button>
          <el-button :loading="submitting" type="primary" @click="onSave">保存</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 模板详情（行点击） -->
    <el-dialog v-model="detailVisible" :title="`模板详情：${detail?.templateName || ''}`" width="900px">
      <el-descriptions :column="2" border>
        <el-descriptions-item label="编码">{{ detail?.templateCode }}</el-descriptions-item>
        <el-descriptions-item label="名称">{{ detail?.templateName }}</el-descriptions-item>
        <el-descriptions-item label="归属">{{
            companyNames[detail?.companyUscc] || detail?.companyUscc || '全局模板'
          }}
        </el-descriptions-item>
        <el-descriptions-item label="证书类型">{{ detail ? typeText(detail.certType) : '' }}</el-descriptions-item>
        <el-descriptions-item label="业务用途">{{ usageText(detail?.certUsage) }}</el-descriptions-item>
        <el-descriptions-item label="算法">{{ detail?.algorithm }}</el-descriptions-item>
        <el-descriptions-item label="有效期(天)">{{ detail?.validityDays }}</el-descriptions-item>
        <el-descriptions-item label="密钥用途（KeyUsage）">{{ keyUsageText(detail?.keyUsage) }}</el-descriptions-item>
        <el-descriptions-item label="扩展用途（EKU）">{{ ekuText(detail?.extKeyUsage) }}</el-descriptions-item>
        <el-descriptions-item label="策略OID">{{ detail?.policyOid || '-' }}</el-descriptions-item>
        <el-descriptions-item label="内置模板">{{ detail?.builtin === 1 ? '是' : '否' }}</el-descriptions-item>
        <el-descriptions-item label="说明" :span="2">{{ detail?.description || '-' }}</el-descriptions-item>
        <el-descriptions-item label="创建时间">{{ detail?.createdAt || '-' }}</el-descriptions-item>
      </el-descriptions>
      <div class="preview-title">按此模板签出的证书</div>
      <pre class="cert-preview">{{ certPreview }}</pre>
    </el-dialog>
  </div>
</template>

<script setup>
import {computed, onMounted, reactive, ref} from 'vue'
import {ElMessage, ElMessageBox} from 'element-plus'
import {Plus, Refresh, Search} from '@element-plus/icons-vue'
import {
  companyNameMap,
  createTemplate,
  deleteTemplate,
  listCompaniesCached,
  pageTemplates,
  updateTemplate
} from '@/api/system'
import {DEFAULT_PAGE_SIZE, PAGE_SIZES, toTotal} from '@/lib/pagination'
import {useTableMaxHeight} from '@/lib/useTableMaxHeight'

const companyNames = ref({})
const companyOptions = ref([])

const loading = ref(false)
const rows = ref([])
const total = ref(0)
const query = reactive({pageNo: 1, pageSize: DEFAULT_PAGE_SIZE, keyword: ''})

// 两卡式列表页：表格只设最大高度，超高内部滚动
const {queryCardRef, footerRef, tableMaxHeight} = useTableMaxHeight()
const dialogVisible = ref(false)
const editing = ref(false)
const submitting = ref(false)
const detailVisible = ref(false)
const detail = ref(null)
const form = reactive({
  id: null, templateCode: '', templateName: '', certType: 'SERVER', certUsage: '', algorithm: 'SM2',
  validityDays: 365, keyUsageList: [], extKeyUsage: '', policyOid: '', description: '',
  companyScope: 'GLOBAL', companyUscc: ''
})

// X.509 标准字段：页面统一显示「标准英文标识（中文释义）」，与证书里看到的写法一致
const KU_LABELS = {
  digitalSignature: '数字签名',
  nonRepudiation: '不可否认',
  keyEncipherment: '密钥加密',
  dataEncipherment: '数据加密',
  keyAgreement: '密钥协商',
  keyCertSign: '签发下级证书',
  cRLSign: '签发CRL',
  encipherOnly: '仅加密',
  decipherOnly: '仅解密'
}
const EKU_LABELS = {
  serverAuth: '服务端认证',
  clientAuth: '客户端认证',
  codeSigning: '代码签名',
  emailProtection: '邮件保护',
  documentSigning: '文档签名',
  timestamping: '时间戳',
  ocspSigning: 'OCSP签名',
  anyExtendedKeyUsage: '任意用途'
}
const KU_OPTIONS = ['digitalSignature', 'nonRepudiation', 'keyEncipherment', 'keyAgreement', 'keyCertSign', 'cRLSign']
    .map(v => ({value: v, label: `${v} · ${KU_LABELS[v]}`}))
const EKU_OPTIONS = ['serverAuth', 'clientAuth', 'documentSigning', 'emailProtection', 'codeSigning']
    .map(v => ({value: v, label: `${v} · ${EKU_LABELS[v]}`}))

function formatUsageCodes(csv, labels) {
  return String(csv || '').split(',').map(s => s.trim()).filter(Boolean)
      .map(c => (labels[c] ? `${c}（${labels[c]}）` : c))
      .join('、')
}

function keyUsageText(csv) {
  return formatUsageCodes(csv, KU_LABELS)
}

function ekuText(csv) {
  return formatUsageCodes(csv, EKU_LABELS)
}

function typeText(t) {
  return {SERVER: '服务端', CLIENT: '客户端', SUB_CA: '二级CA'}[t] || t
}

function usageText(u) {
  return {PERSON_SIGN: '人员签名', DEVICE_COMM: '设备通信', SERVER_TLS: '服务端TLS', OTHER: '其他'}[u] || ''
}

/**
 * 签发效果预览：把模板字段直接落到证书结构上。
 * 依赖方（浏览器/医保网关/验签服务）只认下面这些扩展，模板改的就是这些字节。
 */
const certPreview = computed(() => {
  const t = detail.value
  if (!t) return ''
  const isSubCa = t.certType === 'SUB_CA'
  const isPerson = t.certType === 'CLIENT'
  const ku = String(t.keyUsage || '').split(',').map(s => s.trim()).filter(Boolean).join(', ') || '（未配置）'
  return [
    'Certificate:',
    `    Subject: CN=<${isPerson ? '姓名' : '设备/系统名称'}>, OU=<${isPerson ? '工号' : '设备编号'}>, O=<公司主体>` +
    (isSubCa ? `, CN=<系统名> SubCA` : ''),
    `    Issuer:  ${isSubCa ? 'CSSL ROOT CA - <公司>' : 'CSSL SubCA - <目标系统>'}`,
    `    Validity: ${t.validityDays} 天`,
    `    Public Key: ${t.algorithm === 'RSA2048' ? 'RSA 2048' : 'SM2 (sm2p256v1)'}`,
    '    X509v3 extensions:',
    `        basicConstraints: ${isSubCa ? 'CA:TRUE, pathlen=1' : 'CA:FALSE'}`,
    `        keyUsage: ${ku} [critical]`,
    `        extendedKeyUsage: ${t.extKeyUsage || '（无）'}`,
    `        certificatePolicies: ${t.policyOid || '（无）'}`,
    `        subjectAltName: ${isPerson || isSubCa ? '（不适用）' : '申请时填写的域名/IP（可选）'}`,
    `        authorityKeyIdentifier / subjectKeyIdentifier / CRL分发点 / OCSP地址: 签发时统一写入`
  ].join('\n')
})

function onRowDetail(row) {
  detail.value = row
  detailVisible.value = true
}

function fillForm(row) {
  Object.assign(form, {
    id: row.id, templateCode: row.templateCode, templateName: row.templateName, certType: row.certType,
    certUsage: row.certUsage || '',
    algorithm: row.algorithm, validityDays: row.validityDays,
    keyUsageList: row.keyUsage ? row.keyUsage.split(',').map(s => s.trim()) : [],
    extKeyUsage: row.extKeyUsage || '', policyOid: row.policyOid || '', description: row.description || '',
    companyScope: 'GLOBAL'
  })
}

async function load() {
  loading.value = true
  try {
    const res = await pageTemplates({
      pageNo: query.pageNo,
      pageSize: query.pageSize,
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

function handleSearch() {
  query.pageNo = 1
  load()
}

function handleReset() {
  query.keyword = ''
  handleSearch()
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

function openCreate() {
  editing.value = false
  fillForm({
    id: null,
    templateCode: '',
    templateName: '',
    certType: 'SERVER',
    certUsage: '',
    algorithm: 'SM2',
    validityDays: 365,
    keyUsage: '',
    extKeyUsage: '',
    policyOid: '',
    description: ''
  })
  // 缺省建全局模板；归属指定公司时按 companyOptions 选择
  form.companyScope = 'GLOBAL'
  form.companyUscc = companyOptions.value.find(o => o.status === 'ACTIVE')?.uscc || ''
  dialogVisible.value = true
}

function openEdit(row) {
  editing.value = true
  fillForm(row)
  dialogVisible.value = true
}

async function onSave() {
  if (!form.templateCode.trim() || !form.templateName.trim()) {
    ElMessage.warning('请填写模板编码与名称')
    return
  }
  if (!form.keyUsageList.length) {
    ElMessage.warning('请至少选择一项 KeyUsage')
    return
  }
  const payload = {
    templateCode: form.templateCode,
    templateName: form.templateName,
    certType: form.certType,
    certUsage: form.certType === 'SUB_CA' ? '' : (form.certUsage || ''),
    algorithm: form.algorithm,
    validityDays: String(form.validityDays),
    keyUsage: form.keyUsageList.join(','),
    extKeyUsage: form.extKeyUsage || '',
    policyOid: form.policyOid || '',
    description: form.description || ''
  }
  // 建模板归属口径显式传：全局模板 companyUscc=''；指定公司=所选公司（公司账号由后端锁本域）
  if (!editing.value) {
    if (form.companyScope === 'ORG' && !form.companyUscc) {
      ElMessage.warning('请选择模板归属公司')
      return
    }
    payload.companyUscc = form.companyScope === 'ORG' ? form.companyUscc : ''
  }
  submitting.value = true
  try {
    if (editing.value) {
      await updateTemplate(form.id, payload)
      ElMessage.success('模板已更新')
    } else {
      await createTemplate(payload)
      ElMessage.success('模板创建成功')
    }
    dialogVisible.value = false
    load()
  } finally {
    submitting.value = false
  }
}

async function onDelete(row) {
  await ElMessageBox.confirm(`确定删除模板「${row.templateName}」吗？`, '提示', {type: 'warning'})
  await deleteTemplate(row.id)
  ElMessage.success('模板已删除')
  load()
}

onMounted(async () => {
  load()
  companyNames.value = await companyNameMap()
  companyOptions.value = await listCompaniesCached()
})
</script>

<style scoped>
.preview-title {
  margin: 16px 0 6px;
  font-size: 13px;
  font-weight: 600;
  color: #303133;
}

.cert-preview {
  margin: 0;
  padding: 12px 14px;
  font-family: 'JetBrains Mono', Consolas, monospace;
  font-size: 12px;
  line-height: 1.7;
  color: #303133;
  background: #f5f7fa;
  border-radius: 4px;
  white-space: pre-wrap;
  word-break: break-all;
}
</style>
