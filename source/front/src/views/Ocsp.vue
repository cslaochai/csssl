<template>
  <div class="ocsp-page">
    <el-card ref="queryCardRef" class="query-card" shadow="never">
      <div class="table-toolbar">
        <div class="section-title">OCSP 证书状态查询</div>
      </div>

      <el-form label-width="92px">
        <el-form-item label="公司域">
          <el-select v-model="companyUscc" placeholder="选择公司域" style="width: 260px">
            <el-option
                v-for="o in companyOptions"
                :key="o.uscc"
                :label="o.companyName ? `${o.companyName}（${o.uscc}）` : o.uscc"
                :value="o.uscc"
            />
          </el-select>
        </el-form-item>
        <el-form-item label="验证用途">
          <el-select v-model="purpose" clearable placeholder="可选：限定证书用途" style="width: 260px">
            <el-option label="服务端认证" value="serverAuth"/>
            <el-option label="客户端认证" value="clientAuth"/>
          </el-select>
        </el-form-item>
        <el-form-item label="证书 PEM">
          <el-input
              v-model="certPem"
              :autosize="{ minRows: 8, maxRows: 18 }"
              placeholder="-----BEGIN CERTIFICATE-----&#10;...&#10;-----END CERTIFICATE-----"
              type="textarea"
          />
        </el-form-item>
        <el-form-item>
          <el-button :icon="Search" :loading="verifying" type="primary" @click="onVerify">查询</el-button>
        </el-form-item>
      </el-form>
    </el-card>

    <el-card v-if="result" class="result-card" shadow="never">
      <div class="verdict" :class="`verdict--${verdict.tone}`">
        <div class="verdict-icon">
          <el-icon><component :is="verdict.icon"/></el-icon>
        </div>
        <div class="verdict-main">
          <div class="verdict-title">{{ verdict.title }}</div>
          <div class="verdict-sub">{{ verdict.subTitle }}</div>
        </div>
      </div>

      <div class="info-grid">
        <div
            v-for="item in fieldItems"
            :key="item.key"
            class="info-item"
            :class="{ 'span-2': item.span2 }"
        >
          <div class="info-label">{{ item.label }}</div>
          <div class="info-value" :class="{ mono: item.mono }">{{ displayValue(item.key) }}</div>
        </div>
      </div>
    </el-card>
  </div>
</template>

<script setup>
import {computed, onMounted, ref} from 'vue'
import {ElMessage} from 'element-plus'
import {CircleCloseFilled, QuestionFilled, Search, SuccessFilled} from '@element-plus/icons-vue'
import {listCompaniesCached, verifyCertPublic} from '@/api/system'

const companyUscc = ref('')
const companyOptions = ref([])
const certPem = ref('')
const purpose = ref('')
const verifying = ref(false)
const result = ref(null)

onMounted(async () => {
  companyOptions.value = await listCompaniesCached()
  // 缺省选中首个启用公司，避免空域提交
  const active = companyOptions.value.find(o => o.status === 'ACTIVE') || companyOptions.value[0]
  companyUscc.value = active?.uscc || ''
})

/** 三态（后端返回，对齐 OCSP）：good / revoked / unknown */
const resultState = computed(() => {
  const d = result.value
  if (!d) return ''
  return String(d.status || d.certStatus || d.state || '').toLowerCase()
})

/**
 * 判定结论：status 只管吊销维度，valid 才管全链（验签+有效期+用途）。
 * 因此「已过期但未吊销」是 status=good / valid=false，不能只按 status 显示"有效"。
 */
const verdict = computed(() => {
  const d = result.value || {}
  const state = resultState.value
  const msg = d.message || ''
  if (d.valid === true) {
    return {tone: 'success', icon: SuccessFilled, title: '校验通过', subTitle: '证书可信、未过期、未吊销'}
  }
  if (state === 'revoked') {
    return {tone: 'danger', icon: CircleCloseFilled, title: '证书已吊销', subTitle: msg || '该证书已进入 CRL，请勿继续信任'}
  }
  if (state === 'unknown') {
    return {tone: 'warning', icon: QuestionFilled, title: '状态未知', subTitle: msg || '不在本公司签发范围或序列号未命中'}
  }
  return {tone: 'danger', icon: CircleCloseFilled, title: '校验不通过', subTitle: msg || '证书未通过链校验'}
})

// 明细字段：label 纯中文；span2 占满整行；mono 用于序列号/算法等长串标识
const fieldItems = [
  {key: 'subjectCn', label: '主体'},
  {key: 'issuerCn', label: '签发者', span2: true},
  {key: 'serialHex', label: '序列号', mono: true},
  {key: 'algorithm', label: '签名算法', mono: true},
  {key: 'validFrom', label: '生效时间'},
  {key: 'validTo', label: '失效时间'},
  {key: 'statusText', label: '状态说明'},
  {key: 'message', label: '校验信息', span2: true}
]

function displayValue(key) {
  const v = result.value?.[key]
  if (v === null || v === undefined || v === '') return '-'
  return typeof v === 'object' ? JSON.stringify(v) : String(v)
}

async function onVerify() {
  if (!certPem.value.trim()) {
    ElMessage.warning('请粘贴证书 PEM')
    return
  }
  verifying.value = true
  try {
    const res = await verifyCertPublic(companyUscc.value, {
      certPem: certPem.value.trim(),
      purpose: purpose.value || undefined
    })
    result.value = res.data
  } catch (e) {
    result.value = null
    // 公司无根/证书不属该域等错误由拦截器提示
  } finally {
    verifying.value = false
  }
}
</script>

<style scoped>
.ocsp-page {
  width: 100%;
  max-width: 1080px;
  margin: 0 auto;
}

.section-title {
  font-size: 15px;
  font-weight: 600;
  color: var(--his-title);
}

/* 本页为纵向逐项表单，恢复表单项间距（全局 query-card 为横排 inline 清零） */
.ocsp-page .query-card .el-form-item {
  margin-bottom: 18px;
}

.ocsp-page .query-card .el-form-item:last-child {
  margin-bottom: 0;
}

.result-card {
  margin-bottom: 12px;
}

/* ===== 结论横幅 ===== */
.verdict {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 16px 18px;
  border-radius: var(--his-radius);
  border-left: 4px solid;
  margin-bottom: 20px;
}

.verdict-icon {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 42px;
  height: 42px;
  border-radius: 50%;
  flex-shrink: 0;
  background: rgba(255, 255, 255, 0.75);
}

.verdict-icon .el-icon {
  font-size: 24px;
}

.verdict-title {
  font-size: 16px;
  font-weight: 600;
  line-height: 1.3;
}

.verdict-sub {
  margin-top: 4px;
  font-size: 13px;
  color: #5b7893;
  line-height: 1.5;
}

.verdict--success {
  background: #ecf7f1;
  border-left-color: #2ea47a;
}

.verdict--success .verdict-icon,
.verdict--success .verdict-icon .el-icon {
  color: #2ea47a;
}

.verdict--success .verdict-title {
  color: #1f7a5c;
}

.verdict--danger {
  background: #fdeeee;
  border-left-color: #f56c6c;
}

.verdict--danger .verdict-icon,
.verdict--danger .verdict-icon .el-icon {
  color: #f56c6c;
}

.verdict--danger .verdict-title {
  color: #c44545;
}

.verdict--warning {
  background: #fdf6ec;
  border-left-color: #e6a23c;
}

.verdict--warning .verdict-icon,
.verdict--warning .verdict-icon .el-icon {
  color: #e6a23c;
}

.verdict--warning .verdict-title {
  color: #b87d1f;
}

/* ===== 明细网格 ===== */
.info-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 16px 28px;
}

.info-item.span-2 {
  grid-column: span 2;
}

.info-label {
  font-size: 12px;
  color: #94a3b8;
  margin-bottom: 5px;
}

.info-value {
  font-size: 13px;
  color: #1f2d3d;
  line-height: 1.6;
  word-break: break-all;
}

.info-value.mono {
  font-family: Consolas, Menlo, monospace;
  font-size: 12.5px;
}
</style>
