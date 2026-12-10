# db —— 建库、种子与清库脚本

这里是**可执行入口**。表结构与种子的**维护源**在 `docs/` 下，按业务域分文件维护；本目录的 SQL 是由源合并出来的**产物**。

```
docs/01-初始化DDL/NN-模块（细分）.sql    ← 改结构改这里（13 个业务域，75 张表）
docs/02-铺底基础数据/*/00_import.sql     ← 改种子改这里（8 个目录：系统基础·证书模板·工作流·系统参数·字典·菜单与权限点·证书策略与通知模板·定时任务）
docs/03-运维脚本/01-清库重建（dev）.sql  ← 改清库口径改这里
                ↓  bash source/ssl_backend/db/build-from-docs.sh
db/schema.sql            全量建表（75 张）
db/reset.sql             DROP 全部表（连账号）
db/reset-keep-users.sql  清 61 张业务表，保留 14 张种子表与平台账号
db/init-key-admins.sql   平台级账号 admin + keyman1~5
db/data/init-dml.sql     种子：角色·权限·菜单·参数·字典·模板·策略·通知·定时任务·流程定义
```

**不要直接改产物**——下一次 `build-from-docs.sh` 会把它覆盖掉。

## 首次建库

```bash
mysql -h <host> -u <user> -p -e \
  "CREATE DATABASE ssl_ca DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"

mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/schema.sql
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/data/init-dml.sql
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/init-key-admins.sql
```

应用启动**不执行任何 DDL**（`spring.sql.init.mode=never`），只做幂等播种与密钥自愈。

## 一键重建（dev）

```bash
MYSQL_PWD='***' bash source/ssl_backend/db/reset-dev-db.sh -y
# 顺序：建库 → reset.sql（DROP 全部）→ schema.sql → data/init-dml.sql → init-key-admins.sql → 清空 store-dir
```

口令走 `MYSQL_PWD`，不写进命令行。只清业务数据、保留账号与种子，用 `reset-keep-users.sql`。

## 几条硬约束

- **清库前必须备份**库和 `store-dir/master.key`：`ssl_key_vault` 的密文只认写入时那把 KEK，丢了旧私钥永久解不开。
- **磁盘要一起清**（`source/ssl_backend/data/certs`）：残留的旧根CA份额文件会被"5 份齐全"判据误命中，新公司拿到错份额后签名挑战必然失败。
- **保管人下拉依赖 5 个 KEY_ADMIN 平台账号**（`init-key-admins.sql`）：建公司时该公司账号还不存在，只能选平台级账号，没有这 5 个账号就建不了公司。
- **表结构无外键**，`reset.sql` 里 `FOREIGN_KEY_CHECKS` 只是习惯性兜底；建表脚本非幂等，空库执行，改结构请走 ALTER 或重建。
- 结构改动后两件事一起做：改 `docs/01-初始化DDL` 对应模块文件 → 重跑 `build-from-docs.sh` → 同步 `docs/00-开发文档/107-数据库表清单.md`。