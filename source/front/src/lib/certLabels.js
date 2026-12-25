// 证书域状态/类型的唯一前端展示口径。后端枚举码仍用于查询和接口，页面不直接展示英文码。
const CERT_STATUS_TEXT = Object.freeze({
  VALID: '有效',
  EXPIRED: '已过期',
  REVOKED: '已吊销',
  FROZEN: '已挂起',
  SUSPENDED: '已挂起'
})

const CERT_STATUS_TAG_TYPE = Object.freeze({
  VALID: 'success',
  EXPIRED: 'info',
  REVOKED: 'danger',
  FROZEN: 'warning',
  SUSPENDED: 'warning'
})

const CERT_TYPE_TEXT = Object.freeze({
  ROOT: '根CA',
  SUB_CA: '二级CA',
  SERVER: '服务端',
  CLIENT: '客户端'
})

const CERT_TYPE_TAG_TYPE = Object.freeze({
  ROOT: 'danger',
  SUB_CA: 'warning',
  SERVER: '',
  CLIENT: 'success'
})

const ROOT_KEY_STATE_TEXT = Object.freeze({
  ONLINE: '在线',
  SEALED: '已封存',
  THRESHOLD: '门限分持',
  SHARES: '门限分持',
  MISSING: '缺失'
})

const ROOT_KEY_STATE_TAG_TYPE = Object.freeze({
  ONLINE: 'success',
  SEALED: 'warning',
  THRESHOLD: 'primary',
  SHARES: 'primary',
  MISSING: 'danger'
})

function mapLabel(map, value, emptyText = '') {
  if (value === null || value === undefined || value === '') return emptyText
  return map[value] || '未知状态'
}

export function certStatusText(status) {
  return mapLabel(CERT_STATUS_TEXT, status)
}

export function certStatusTagType(status) {
  return CERT_STATUS_TAG_TYPE[status] || 'info'
}

export function certTypeText(type) {
  if (type === null || type === undefined || type === '') return ''
  return CERT_TYPE_TEXT[type] || '未知类型'
}

export function certTypeTagType(type) {
  return CERT_TYPE_TAG_TYPE[type] || 'info'
}

export function rootKeyStateText(state) {
  return mapLabel(ROOT_KEY_STATE_TEXT, state)
}

export function rootKeyStateTagType(state) {
  return ROOT_KEY_STATE_TAG_TYPE[state] || 'info'
}
