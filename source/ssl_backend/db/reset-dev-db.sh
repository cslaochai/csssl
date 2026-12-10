#!/usr/bin/env bash
# 一键重建 dev 库（结构 + 种子 + 平台账号），可选清空磁盘密钥目录。
#
# 用法：
#   bash source/ssl_backend/db/reset-dev-db.sh                 # 交互确认后执行
#   bash source/ssl_backend/db/reset-dev-db.sh -y              # 跳过确认
#   DB_HOST=192.168.88.132 DB_PORT=3306 DB_NAME=ssl_ca DB_USER=xz_feng \
#     bash source/ssl_backend/db/reset-dev-db.sh -y
#
# 口令走环境变量 MYSQL_PWD（不出现在命令行与进程列表里）：
#   MYSQL_PWD='Feng123456!' bash source/ssl_backend/db/reset-dev-db.sh -y
#
# ⚠️ 会删掉全部表与账号。只清业务数据请改用 reset-keep-users.sql。
# ⚠️ 清库前先备份库和 store-dir/master.key —— 旧密文只认旧 KEK。
set -euo pipefail

DB_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$DB_DIR/../../.." && pwd)"

DB_HOST="${DB_HOST:-192.168.88.132}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-ssl_ca}"
DB_USER="${DB_USER:-xz_feng}"
STORE_DIR="${SSL_STORE_DIR:-$ROOT/source/ssl_backend/data/certs}"
ASSUME_YES=0
[ "${1:-}" = "-y" ] && ASSUME_YES=1

MYSQL=(mysql --default-character-set=utf8mb4 -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER")

if [ -z "${MYSQL_PWD:-}" ]; then
  echo "缺少 MYSQL_PWD 环境变量（口令不要写在命令行里）" >&2
  exit 1
fi

echo "目标： $DB_USER@$DB_HOST:$DB_PORT/$DB_NAME"
echo "磁盘： $STORE_DIR"
if [ "$ASSUME_YES" -ne 1 ]; then
  read -r -p "会 DROP 全部表并重灌种子，确认继续？(yes/no) " ans
  [ "$ans" = "yes" ] || { echo "已取消"; exit 0; }
fi

echo "[1/5] 建库（如不存在）"
"${MYSQL[@]}" -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"

echo "[2/5] DROP 全部表"
"${MYSQL[@]}" "$DB_NAME" < "$DB_DIR/reset.sql"

echo "[3/5] 建表（75 张）"
"${MYSQL[@]}" "$DB_NAME" < "$DB_DIR/schema.sql"

echo "[4/5] 铺底种子"
"${MYSQL[@]}" "$DB_NAME" < "$DB_DIR/data/init-dml.sql"
"${MYSQL[@]}" "$DB_NAME" < "$DB_DIR/init-key-admins.sql"

echo "[5/5] 清空磁盘密钥目录（残留旧根CA份额会让新公司拿到错份额）"
if [ -d "$STORE_DIR" ]; then
  rm -rf "${STORE_DIR:?}/"*
  echo "  已清空 $STORE_DIR"
else
  echo "  目录不存在，跳过"
fi

echo "完成。启动后端会自愈生成根CA + SUB_CA + 5 份门限份额；公司请手工新建。"