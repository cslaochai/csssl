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
        <el-table-column class-name="cell-mono" label="角色编码" prop="roleCode" width="180"/>
        <el-table-column label="角色名称" prop="roleName" width="170"/>
        <el-table-column label="角色类型" width="100">
          <template #default="{ row }">
            <el-tag :type="row.builtin === 1 ? 'danger' : 'success'" effect="plain" size="small">
              {{ row.builtin === 1 ? '系统角色' : '自定义角色' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="职责说明" min-width="260" prop="roleDesc" show-overflow-tooltip/>
        <el-table-column label="状态" width="80">
          <template #default="{ row }">
            <el-tag :type="row.status === 1 ? 'success' : 'info'" size="small">{{
                row.status === 1 ? '启用' : '停用'
              }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="创建时间" width="180" prop="createdAt"/>
        <el-table-column align="right" fixed="right" label="操作" width="240">
          <template #default="{ row }">
            <el-button link size="small" type="primary" @click="onRowDetail(row)">详情</el-button>
            <el-button v-perm="'role:update'" :icon="Edit" link size="small" type="primary" @click="openEdit(row)">
              编辑
            </el-button>
            <el-button v-perm="'role:perm'" :icon="Setting" link size="small" type="primary" @click="openPerms(row)">
              菜单权限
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
        :title="`配置菜单权限 - ${permRole ? permRole.roleName : ''}`"
        destroy-on-close
        width="760px"
    >
      <div class="perm-summary">
        <span class="perm-summary-item">已授权 <b>{{ checkedCount }}</b> 项</span>
        <span class="perm-summary-ops">
          <el-button size="small" type="primary" @click="checkAllAllowed">勾选全部</el-button>
          <el-button size="small" @click="clearChecked">清空</el-button>
        </span>
      </div>
      <div v-loading="permLoading" class="perm-tree-wrap">
        <el-tree
            ref="permTreeRef"
            :data="permTree"
            :props="{ label: 'label', children: 'children' }"
            :check-strictly="true"
            default-expand-all
            node-key="key"
            show-checkbox
            @check="onTreeCheck"
        >
          <template #default="{ data }">
            <span class="perm-node">
              <span class="perm-node-label">{{ data.label }}</span>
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

    <!-- 角色详情：仅档案信息（授权查看走「菜单权限」按钮） -->
    <el-dialog v-model="detailVisible" :title="`角色详情：${detail?.roleName || ''}`" width="560px">
      <el-descriptions :column="2" label-width="92px" border>
        <el-descriptions-item label="角色编码">{{ detail?.roleCode }}</el-descriptions-item>
        <el-descriptions-item label="角色名称">{{ detail?.roleName }}</el-descriptions-item>
        <el-descriptions-item label="角色类型">{{ detail?.builtin === 1 ? '系统角色' : '自定义角色' }}</el-descriptions-item>
        <el-descriptions-item label="状态">{{ detail?.status === 1 ? '启用' : '停用' }}</el-descriptions-item>
        <el-descriptions-item label="职责说明" :span="2">{{ detail?.roleDesc || '-' }}</el-descriptions-item>
        <el-descriptions-item label="创建时间" :span="2">{{ detail?.createdAt || '-' }}</el-descriptions-item>
      </el-descriptions>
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
import {getMyPerms, getRolePerms, listRoles, saveRolePerms, updateRole} from '@/api/system'
import {DEFAULT_PAGE_SIZE, PAGE_SIZES} from '@/lib/pagination'
import {useTableMaxHeight} from '@/lib/useTableMaxHeight'
import {savePerms, saveRoleName} from '@/lib/perm'

const loading = ref(false)
const rows = ref([])
const query = reactive({keyword: '', pageNo: 1, pageSize: DEFAULT_PAGE_SIZE})

const {queryCardRef, footerRef, tableMaxHeight} = useTableMaxHeight()

const filteredRows = computed(() => {
  const kw = query.keyword.trim().toLowerCase()
  return rows.value.filter(r => !kw || `${r.roleCode} ${r.roleName}`.toLowerCase().includes(kw))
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
const editForm = reactive({roleCode: '', roleName: '', roleDesc: ''})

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
    roleDesc: row.roleDesc || ''
  })
  editVisible.value = true
}

function onRowDetail(row) {
  detail.value = row
  detailVisible.value = true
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
      roleDesc: editForm.roleDesc.trim()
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
    permTree.value = buildPermTree(permCatalog.value)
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

// 目录分组与前端路由 meta.group 对齐：目录（一级）→ 菜单（二级）→ 按钮（三级）
const MENU_DIR = {
  'menu:dashboard': 'portal',
  'menu:my-approvals': 'portal',
  'menu:applications': 'business',
  'menu:certs': 'business',
  'menu:crl': 'business',
  'menu:ocsp': 'business',
  'menu:tsa': 'business',
  'menu:root-ca': 'business',
  'menu:companies': 'company',
  'menu:company-ops': 'company',
  'menu:templates': 'platform',
  'menu:users': 'platform',
  'menu:roles': 'platform',
  'menu:audit': 'platform',
  'menu:workflow': 'platform'
}
const DIR_LABEL = {
  portal: '门户',
  business: '证书业务',
  company: '公司管理',
  platform: '平台管理'
}

/** 按钮归属菜单（按编码前缀归到对应二级菜单） */
function actionMenu(code) {
  if (code.startsWith('app:')) return 'menu:applications'
  if (code.startsWith('cert:')) return 'menu:certs'
  if (code.startsWith('crl:')) return 'menu:crl'
  if (code.startsWith('template:')) return 'menu:templates'
  if (code.startsWith('ca:')) return 'menu:root-ca'
  if (code === 'company:create' || code.startsWith('apiclient:')) return 'menu:companies'
  if (code.startsWith('company:op:')) return 'menu:company-ops'
  if (code.startsWith('user:')) return 'menu:users'
  if (code.startsWith('role:')) return 'menu:roles'
  if (code.startsWith('audit:')) return 'menu:audit'
  if (code.startsWith('workflow:')) return 'menu:workflow'
  return null
}

function buildPermTree(catalog) {
  const menus = catalog.filter(i => i.type === 'MENU')
  const actions = catalog.filter(i => i.type === 'ACTION')
  const dirNodes = []
  const dirMap = new Map()
  const menuByCode = new Map()
  for (const m of menus) {
    const dir = MENU_DIR[m.code] || 'platform'
    if (!dirMap.has(dir)) {
      const node = {key: `dir:${dir}`, label: DIR_LABEL[dir] || dir, isDir: true, children: []}
      dirMap.set(dir, node)
      dirNodes.push(node)
    }
    const menuNode = {key: m.code, label: m.name, allowed: m.allowed, disabled: !m.allowed, children: []}
    dirMap.get(dir).children.push(menuNode)
    menuByCode.set(m.code, menuNode)
  }
  for (const a of actions) {
    const parent = menuByCode.get(actionMenu(a.code))
    const node = {key: a.code, label: a.name, allowed: a.allowed, disabled: !a.allowed}
    if (parent) parent.children.push(node)
  }
  return dirNodes
}

function collectChecked() {
  const tree = permTreeRef.value;
  if (!tree) return []
  const keys = [...(tree.getCheckedKeys() || []), ...(tree.getHalfCheckedKeys() || [])]
  return keys.filter(k => !String(k).startsWith('dir:'))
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
:deep(.el-descriptions__label) {
  white-space: nowrap;
  width: 92px;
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
  justify-content: space-between;
  gap: 16px;
  padding: 6px 0 10px;
  font-size: 13px;
  color: #606266;
}

.perm-summary-ops {
  display: inline-flex;
  gap: 8px;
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
</style>
