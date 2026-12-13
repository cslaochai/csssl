<template>
  <div>
    <!-- 查询卡：角色档案由 GM/T 0034 固化，本页只做档案维护与权限授权 -->
    <el-card ref="queryCardRef" class="query-card" shadow="never">
      <div class="query-wrap">
        <el-form :model="query" inline>
          <el-form-item label="角色">
            <el-input
                v-model="query.keyword"
                clearable
                placeholder="角色名称/编码"
                style="width: 200px"
                @keyup.enter="handleSearch"
            />
          </el-form-item>
          <el-form-item label="状态">
            <el-select v-model="query.status" clearable placeholder="全部" style="width: 120px" @change="handleSearch">
              <el-option :value="1" label="启用"/>
              <el-option :value="0" label="停用"/>
            </el-select>
          </el-form-item>
          <el-form-item>
            <el-button :icon="Search" type="primary" @click="handleSearch">搜索</el-button>
            <el-button :icon="Refresh" @click="handleReset">重置</el-button>
          </el-form-item>
        </el-form>
        <div class="query-actions">
          <el-tooltip content="六类角色由 GM/T 0034 分权职责固化：编码不可改、角色不可增删" placement="top">
            <el-tag effect="plain" type="info">六类法定角色</el-tag>
          </el-tooltip>
        </div>
      </div>
    </el-card>

    <!-- 表格卡 -->
    <el-card class="table-card" shadow="never">
      <el-table v-loading="loading" :data="pageRows" :max-height="tableMaxHeight" stripe style="width: 100%">
        <el-table-column class-name="cell-mono" label="角色编码" prop="roleCode" width="150"/>
        <el-table-column label="角色名称" prop="roleName" width="180"/>
        <el-table-column label="职责说明" min-width="360" prop="roleDesc" show-overflow-tooltip/>
        <el-table-column align="right" fixed="right" label="操作" width="220">
          <template #default="{ row }">
            <el-button link size="small" type="primary" @click="onRowDetail(row)">详情</el-button>
            <el-button v-perm="'role:update'" :icon="Edit" link size="small" type="primary" @click="openEdit(row)">
              编辑
            </el-button>
            <el-button v-perm="'role:perm'" :icon="Setting" link size="small" type="primary" @click="openPerms(row)">
              角色授权
            </el-button>
          </template>
        </el-table-column>
      </el-table>
      <div ref="footerRef" class="list-footer">
        <el-pagination
            v-model:current-page="query.pageNo"
            v-model:page-size="query.pageSize"
            :page-sizes="PAGE_SIZES"
            :total="filteredRows.length"
            layout="total, sizes, prev, pager, next, jumper"
            @size-change="handleSizeChange"
            @current-change="handleCurrentChange"
        />
      </div>
    </el-card>

    <!-- 编辑角色档案：编码只读，名称/职责/排序/启停可维护 -->
    <el-dialog v-model="editVisible" :close-on-click-modal="false" title="编辑角色" width="540px">
      <el-form :model="editForm" label-width="90px">
        <el-form-item label="角色编码">
          <el-input v-model="editForm.roleCode" disabled/>
          <div class="form-hint">编码由 GM/T 0034 分权职责固化，不可修改；角色不可增删。</div>
        </el-form-item>
        <el-form-item label="角色名称" required>
          <el-input v-model="editForm.roleName" maxlength="64" placeholder="页面展示名称" show-word-limit/>
        </el-form-item>
        <el-form-item label="职责说明">
          <el-input
              v-model="editForm.roleDesc"
              :rows="3"
              maxlength="500"
              placeholder="对应 GM/T 0034 的分权职责"
              show-word-limit
              type="textarea"
          />
        </el-form-item>
        <el-form-item label="排序号">
          <el-input-number v-model="editForm.sortOrder" :max="999" :min="0" controls-position="right"/>
        </el-form-item>
        <el-form-item label="状态">
          <el-switch
              v-model="editForm.status"
              :active-value="1"
              :disabled="editForm.roleCode === 'ADMIN'"
              :inactive-value="0"
              active-text="启用"
              inactive-text="停用"
          />
          <div class="form-hint">
            {{
              editForm.roleCode === 'ADMIN'
                  ? '系统管理员角色不可停用（避免无人可管理角色与账号）'
                  : '停用后该角色账号立即不可登录，已登录会话下一次请求即失效'
            }}
          </div>
        </el-form-item>
      </el-form>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="editVisible = false">取消</el-button>
          <el-button :loading="editSubmitting" type="primary" @click="onSaveEdit">保存</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 权限配置：菜单 + 按钮，越法定边界置灰不可勾选 -->
    <el-dialog
        v-model="permVisible"
        :close-on-click-modal="false"
        :title="`角色授权 - ${permRole ? permRole.roleName : ''}`"
        destroy-on-close
        width="760px"
    >
      <el-alert
          :closable="false"
          show-icon
          style="margin-bottom: 12px"
          title="只能在该角色的法定职责边界内授权：置灰项超出 GM/T 0034 分权边界，不可勾选；保存后即时生效"
          type="warning"
      />
      <div class="perm-summary">
        <span class="perm-summary-item">已授权 <b>{{ checkedCount }}</b> 项</span>
        <span class="perm-summary-item">法定可授 {{ permCatalog.filter(i => i.allowed).length }} 项</span>
        <el-button link size="small" type="primary" @click="checkAllAllowed">勾选全部可授权项</el-button>
        <el-button link size="small" type="danger" @click="clearChecked">清空</el-button>
      </div>
      <div v-loading="permLoading" class="perm-tree-wrap">
        <el-tree
            ref="permTreeRef"
            :data="permTree"
            :props="{ label: 'label', children: 'children' }"
            check-strictly
            default-expand-all
            node-key="key"
            show-checkbox
            @check="onTreeCheck"
        >
          <template #default="{ data }">
            <span class="perm-node">
              <span class="perm-node-label">{{ data.label }}</span>
              <el-tag v-if="data.isGroup" effect="plain" size="small" type="info">分组</el-tag>
              <el-tag v-else-if="data.type === 'MENU'" effect="plain" size="small" type="success">菜单</el-tag>
              <el-tag v-else effect="plain" size="small">按钮</el-tag>
              <el-tag v-if="data.isGroup ? false : !data.allowed" effect="plain" size="small"
                      type="danger">法定越界</el-tag>
              <span v-if="data.note" class="perm-node-note">{{ data.note }}</span>
            </span>
          </template>
        </el-tree>
      </div>
      <template #footer>
        <div class="dialog-footer">
          <el-button @click="permVisible = false">取消</el-button>
          <el-button :loading="permSubmitting" type="primary" @click="onSavePerms">保存</el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 角色详情：档案信息 + 已授权的菜单/按钮明细（只读，供管理员巡检） -->
    <el-dialog v-model="detailVisible" :title="`角色详情：${detail?.roleName || ''}`" width="960px">
      <el-descriptions :column="2" border>
        <el-descriptions-item label="角色编码">{{ detail?.roleCode }}</el-descriptions-item>
        <el-descriptions-item label="角色名称">{{ detail?.roleName }}</el-descriptions-item>
        <el-descriptions-item label="职责说明" :span="2">{{ detail?.roleDesc || '-' }}</el-descriptions-item>
      </el-descriptions>

      <div class="detail-perm-head">
        <span class="detail-perm-title">已授权权限</span>
      </div>
      <el-alert
          v-if="detailPerm.error"
          :closable="false"
          :title="detailPerm.error"
          show-icon
          type="warning"
      />
      <div v-else v-loading="detailPerm.loading" class="detail-perm-wrap">
        <div v-for="g in detailPerm.groups" :key="g.group" class="detail-perm-group">
          <div class="detail-perm-group-title">
            <span>{{ g.group }}</span>
            <span class="detail-perm-group-count">{{ g.granted.length }}/{{ g.total }}</span>
          </div>
          <div class="detail-perm-tags">
            <el-tag
                v-for="item in g.granted"
                :key="item.code"
                :type="item.type === 'MENU' ? 'success' : 'primary'"
                effect="light"
                size="small"
            >
              {{ item.name }}
            </el-tag>
            <el-tooltip
                v-for="item in g.rest"
                :key="item.code"
                :content="`法定可授但未授权：${item.name}`"
                placement="top"
            >
              <el-tag class="detail-perm-tag-off" effect="plain" size="small" type="info">{{ item.name }}</el-tag>
            </el-tooltip>
          </div>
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
import {computed, nextTick, onMounted, reactive, ref} from 'vue'
import {ElMessage} from 'element-plus'
import {Edit, Refresh, Search, Setting} from '@element-plus/icons-vue'
import {getMyPerms, getRolePerms, getRolePermView, listRoles, saveRolePerms, updateRole} from '@/api/system'
import {DEFAULT_PAGE_SIZE, PAGE_SIZES} from '@/lib/pagination'
import {useTableMaxHeight} from '@/lib/useTableMaxHeight'
import {savePerms, saveRoleName} from '@/lib/perm'

const loading = ref(false)
const rows = ref([])
const query = reactive({keyword: '', status: '', pageNo: 1, pageSize: DEFAULT_PAGE_SIZE})

const {queryCardRef, footerRef, tableMaxHeight} = useTableMaxHeight()

const filteredRows = computed(() => {
  const kw = query.keyword.trim().toLowerCase()
  const hasStatus = query.status === 0 || query.status === 1
  return rows.value.filter(r => {
    if (kw && !`${r.roleCode} ${r.roleName}`.toLowerCase().includes(kw)) return false
    if (hasStatus && r.status !== query.status) return false
    return true
  })
})
const pageRows = computed(() => {
  const start = (query.pageNo - 1) * query.pageSize
  return filteredRows.value.slice(start, start + query.pageSize)
})

// ===== 编辑角色档案 =====
const editVisible = ref(false)
const editSubmitting = ref(false)
const detailVisible = ref(false)
const detail = ref(null)
const editForm = reactive({roleCode: '', roleName: '', roleDesc: '', sortOrder: 0, status: 1})

// ===== 权限配置 =====
const permVisible = ref(false)
const permLoading = ref(false)
const permSubmitting = ref(false)
const permRole = ref(null)
const permCatalog = ref([])
const permTree = ref([])
const permTreeRef = ref(null)
const checkedCount = ref(0)

async function load() {
  loading.value = true
  try {
    const res = await listRoles()
    rows.value = res.data || []
    const maxPage = Math.max(1, Math.ceil(filteredRows.value.length / query.pageSize))
    if (query.pageNo > maxPage) query.pageNo = maxPage
  } catch (e) {
    // 错误提示已由拦截器统一处理
  } finally {
    loading.value = false
  }
}

function handleSearch() {
  query.pageNo = 1
}

function handleReset() {
  query.keyword = ''
  query.status = ''
  query.pageNo = 1
}

function handleSizeChange(val) {
  query.pageSize = val
  query.pageNo = 1
}

function handleCurrentChange(val) {
  query.pageNo = val
}

function openEdit(row) {
  Object.assign(editForm, {
    roleCode: row.roleCode,
    roleName: row.roleName,
    roleDesc: row.roleDesc || '',
    sortOrder: row.sortOrder ?? 0,
    status: row.status
  })
  editVisible.value = true
}

function onRowDetail(row) {
  detail.value = row
  detailVisible.value = true
  loadDetailPerm(row.roleCode)
}

// ===== 详情里的授权明细（只读） =====
const detailPerm = reactive({
  loading: false,
  error: '',
  groups: []
})

async function loadDetailPerm(roleCode) {
  Object.assign(detailPerm, {
    loading: true,
    error: '',
    groups: []
  })
  try {
    const res = await getRolePermView(roleCode)
    const data = res.data || {}
    const catalog = data.catalog || []
    const granted = new Set(data.configured || [])
    const groups = []
    const groupMap = new Map()
    for (const item of catalog) {
      // 越界项不进明细：canonical 目录里也不该出现可授之外的授权
      if (!item.allowed) continue
      if (!groupMap.has(item.group)) {
        const g = {group: item.group, granted: [], rest: []}
        groupMap.set(item.group, g)
        groups.push(g)
      }
      const g = groupMap.get(item.group)
      if (granted.has(item.code)) {
        g.granted.push(item)
      } else {
        g.rest.push(item)
      }
    }
    detailPerm.groups = groups
  } catch (e) {
    detailPerm.error = '未能读取该角色的授权明细（仅系统管理员可查看），可尝试「角色授权」或联系系统管理员。'
  } finally {
    detailPerm.loading = false
  }
}

async function onSaveEdit() {
  if (!editForm.roleName.trim()) {
    ElMessage.warning('请填写角色名称')
    return
  }
  editSubmitting.value = true
  try {
    await updateRole(editForm.roleCode, {
      roleName: editForm.roleName.trim(),
      roleDesc: editForm.roleDesc.trim(),
      sortOrder: String(editForm.sortOrder ?? 0),
      status: String(editForm.status)
    })
    ElMessage.success('角色已更新')
    editVisible.value = false
    await load()
    // 改的是当前登录人所属角色时，顶栏名称与权限缓存需要同步
    await refreshOwnPermsIfMine(editForm.roleCode)
  } finally {
    editSubmitting.value = false
  }
}

async function openPerms(row) {
  permRole.value = row
  permCatalog.value = []
  permTree.value = []
  checkedCount.value = 0
  permVisible.value = true
  permLoading.value = true
  try {
    const res = await getRolePerms(row.roleCode)
    const data = res.data || {}
    permCatalog.value = data.catalog || []
    permTree.value = buildTree(permCatalog.value)
    const configured = data.configured || []
    // 只回显合法且允许的叶子（越界项即使库中存在也不勾选）
    const allowedCodes = new Set(permCatalog.value.filter(i => i.allowed).map(i => i.code))
    const checked = configured.filter(code => allowedCodes.has(code))
    // 等弹框与树渲染完成后再回显勾选
    await nextTick()
    permTreeRef.value?.setCheckedKeys(checked)
    checkedCount.value = checked.length
  } catch (e) {
    // 错误提示已由拦截器统一处理
  } finally {
    permLoading.value = false
  }
}

function buildTree(catalog) {
  const groups = []
  const groupMap = new Map()
  for (const item of catalog) {
    if (!groupMap.has(item.group)) {
      const group = {
        key: `group:${item.group}`,
        label: item.group,
        isGroup: true,
        disabled: true,
        children: []
      }
      groupMap.set(item.group, group)
      groups.push(group)
    }
    groupMap.get(item.group).children.push({
      key: item.code,
      label: item.name,
      type: item.type,
      note: item.note,
      allowed: item.allowed,
      disabled: !item.allowed
    })
  }
  return groups
}

function collectChecked() {
  const keys = permTreeRef.value?.getCheckedKeys() || []
  return keys.filter(k => !String(k).startsWith('group:'))
}

function onTreeCheck() {
  checkedCount.value = collectChecked().length
}

function checkAllAllowed() {
  const codes = permCatalog.value.filter(i => i.allowed).map(i => i.code)
  permTreeRef.value?.setCheckedKeys(codes)
  checkedCount.value = codes.length
}

function clearChecked() {
  permTreeRef.value?.setCheckedKeys([])
  checkedCount.value = 0
}

async function onSavePerms() {
  if (!permRole.value) return
  const codes = collectChecked()
  permSubmitting.value = true
  try {
    await saveRolePerms(permRole.value.roleCode, codes)
    ElMessage.success('权限已保存，即时生效')
    permVisible.value = false
    await load()
    await refreshOwnPermsIfMine(permRole.value.roleCode)
  } finally {
    permSubmitting.value = false
  }
}

/** 变更的是当前登录人所属角色时，刷新本地权限缓存与角色名称（侧栏/按钮即时更新） */
async function refreshOwnPermsIfMine(roleCode) {
  if (localStorage.getItem('role') !== roleCode) return
  try {
    const res = await getMyPerms()
    savePerms(res.data?.perms || [])
    saveRoleName(res.data?.roleName || '')
    // 广播给 Layout：侧栏与顶栏角色名无刷新重建
    window.dispatchEvent(new Event('perms-updated'))
  } catch (e) {
    // 失败不阻断保存结果；下次进入页面（Layout）会自动刷新
  }
}

onMounted(load)
</script>

<style scoped>
.cell-count {
  font-variant-numeric: tabular-nums;
}

.perm-count {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  color: #606266;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}

.perm-count b {
  color: #c45656;
  font-weight: 600;
}

.perm-count b.perm-full {
  color: var(--his-primary, #0b4f8a);
}

.perm-count-sep {
  color: #c0c4cc;
}

.detail-perm-head {
  display: flex;
  align-items: center;
  gap: 12px;
  margin: 16px 0 8px;
}

.detail-perm-title {
  font-size: 14px;
  font-weight: 600;
  color: #303133;
}

.detail-perm-stat {
  font-size: 12px;
  color: #606266;
  font-variant-numeric: tabular-nums;
}

.detail-perm-stat b {
  color: var(--his-primary, #0b4f8a);
}

.detail-perm-wrap {
  max-height: 42vh;
  min-height: 120px;
  overflow-y: auto;
  padding: 4px 2px;
}

.detail-perm-group + .detail-perm-group {
  margin-top: 10px;
  padding-top: 10px;
  border-top: 1px dashed #ebeef5;
}

.detail-perm-group-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 6px;
}

.detail-perm-group-count {
  font-size: 12px;
  font-weight: 400;
  color: #909399;
  font-variant-numeric: tabular-nums;
}

.detail-perm-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.detail-perm-tag-off {
  opacity: .55;
}

.form-hint {
  font-size: 12px;
  color: #909399;
  line-height: 1.6;
  margin-top: 4px;
}

.perm-summary {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 6px 0 10px;
  font-size: 13px;
  color: #606266;
}

.perm-summary-item b {
  color: var(--his-primary, #0b4f8a);
}

.perm-tree-wrap {
  max-height: 56vh;
  overflow-y: auto;
  border: 1px solid #ebeef5;
  border-radius: 6px;
  padding: 8px 10px;
}

.perm-node {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  min-width: 0;
}

.perm-node-label {
  font-size: 13px;
  color: #303133;
}

.perm-node-note {
  font-size: 12px;
  color: #909399;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
</style>
