#!/usr/bin/env bash
# 从 docs 的模块脚本合并生成 db/ 下的发布产物。
#
# 为什么要有这一层：
#   结构按模块维护在 docs/01-初始化DDL/*.sql（一个业务域一个文件，便于评审与改动），
#   但项目里建库、清库、CI 拉起环境需要一个「一次性可执行」的入口，
#   所以 db/schema.sql 等文件是 docs 的合并产物 —— 只读产物，不要直接改。
#
# 用法：在仓库根目录执行  bash source/ssl_backend/db/build-from-docs.sh
set -euo pipefail

DB_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$DB_DIR/../../.." && pwd)"
DDL_DIR="$ROOT/docs/01-初始化DDL"
DATA_DIR="$ROOT/docs/02-铺底基础数据"
STAMP="$(date +%Y-%m-%d)"

mkdir -p "$DB_DIR/data"

emit_header() {
  local what="$1"
  local src="$2"
  echo "-- ============================================================"
  echo "-- csssl $what"
  echo "-- 由 $src 合并生成于 $STAMP —— 本文件是产物，勿直接改；改结构请改源文件后重跑"
  echo "-- source/ssl_backend/db/build-from-docs.sh"
  echo "-- ============================================================"
}

# ---------- schema.sql：13 个模块顺序拼接 ----------
TABLE_COUNT=$(grep -h '^CREATE TABLE' "$DDL_DIR"/[0-9][0-9]-*.sql 2>/dev/null | wc -l | tr -d ' ')
{
  emit_header "全量建表脚本（${TABLE_COUNT} 张表）" "docs/01-初始化DDL/NN-模块（细分）.sql"
  echo "-- 用法：空库执行一遍即可；模块文件内含 DROP TABLE，重复执行会重建表。"
  echo "-- 口径：无外键、无种子数据；模块文件内含 DROP/CREATE，按「主表 → 明细表」排列。"
  echo ""
  echo "SET NAMES utf8mb4;"
  echo ""
  for f in "$DDL_DIR"/[0-9][0-9]-*.sql; do
    case "$(basename "$f")" in 00-*) continue ;; esac
    echo ""
    echo "-- ########## $(basename "$f" .sql) ##########"
    echo ""
    grep -v '^SET NAMES' "$f"
  done
} > "$DB_DIR/schema.sql"

# ---------- reset.sql：DROP 全部业务表（连账号一起清） ----------
{
  echo "-- ============================================================"
  echo "-- csssl 彻底重置（连账号一起清）"
  echo "-- 由 docs/01-初始化DDL 的表清单合并生成于 $STAMP"
  echo "-- 用法：mysql ... < db/reset.sql 然后重导 db/schema.sql + data/init-dml.sql + init-key-admins.sql"
  echo "-- ⚠️ 会删掉全部账号与业务数据，执行前务必确认库名。"
  echo "-- ============================================================"
  echo "SET FOREIGN_KEY_CHECKS=0;"
  echo ""
  grep -h '^CREATE TABLE' "$DB_DIR/schema.sql" | sed -E 's/^CREATE TABLE `([a-z0-9_]+)`.*/DROP TABLE IF EXISTS `\1`;/'
  echo ""
  echo "SET FOREIGN_KEY_CHECKS=1;"
} > "$DB_DIR/reset.sql"

# ---------- data/init-dml.sql：铺底种子（角色·权限·模板·流程） ----------
{
  emit_header "铺底种子（角色·权限·证书模板·流程定义）" "docs/02-铺底基础数据/*/00_import.sql"
  echo "-- 可重复导入：每张表先清空再插入。平台账号单独在 init-key-admins.sql。"
  echo "-- 不含任何业务数据（公司/证书/密钥/API客户端由运行时生成）。"
  echo ""
  echo "SET NAMES utf8mb4;"
  echo "SET FOREIGN_KEY_CHECKS=0;"
  echo ""
  for d in "$DATA_DIR"/*/; do
    import="$d/00_import.sql"
    [ -f "$import" ] || continue
    while IFS= read -r line; do
      line="${line%$'\r'}"
      case "$line" in
        SOURCE\ ./*.sql*)
          file="${line#SOURCE ./}"; file="${file%;}"
          # 平台账号单独出 init-key-admins.sql，不重复灌进 init-dml
          [ "$file" = "ssl_sys_user.sql" ] && continue
          echo "-- ----- $(basename "$d") / $file -----"
          grep -v '^SET NAMES' "$d/$file"
          echo ""
          ;;
      esac
    done < "$import"
  done
  echo "SET FOREIGN_KEY_CHECKS=1;"
} > "$DB_DIR/data/init-dml.sql"

# ---------- init-key-admins.sql：平台级账号 ----------
{
  emit_header "平台级系统账号（admin + keyman1~5）" "docs/02-铺底基础数据/01-系统基础（角色·权限·账号）/ssl_sys_user.sql"
  echo "-- 新建公司的保管人下拉只认 KEY_ADMIN 角色，而这 5 个账号是平台级（company_uscc 为空）。"
  echo "-- 没有它们，「新建公司」的保管人下拉是空的、根本建不了公司。"
  echo "-- 口令统一 123456（BCrypt），上线前必须改。"
  echo ""
  grep -v '^SET NAMES' "$DATA_DIR/01-系统基础（角色·权限·账号）/ssl_sys_user.sql"
} > "$DB_DIR/init-key-admins.sql"

# ---------- reset-keep-users.sql：只清业务数据，保留铺底种子 ----------
{
  emit_header "清业务数据（保留角色·权限·模板·流程·平台账号）" "docs/03-运维脚本/01-清库重建（dev）.sql"
  echo "-- 用法：mysql ... < db/reset-keep-users.sql；清完重启后端会自愈重建根CA + SUB_CA + 5 份份额。"
  echo ""
  grep -v '^SET NAMES' "$ROOT/docs/03-运维脚本/01-清库重建（dev）.sql"
} > "$DB_DIR/reset-keep-users.sql"

echo "generated:"
ls -1 "$DB_DIR/schema.sql" "$DB_DIR/reset.sql" "$DB_DIR/reset-keep-users.sql" "$DB_DIR/init-key-admins.sql" "$DB_DIR/data/init-dml.sql"