# db —— 建库、种子与清库脚本

这里是**可执行入口**。表结构与种子的**维护源**在 `docs/` 下，按业务域分文件维护；本目录的 SQL 是由源合并出来的**产物**。

```text
docs/01-初始化DDL/NN-模块（细分）.sql       ← 改结构改这里（13 个编号模块，当前 28 张实际表）
docs/02-铺底基础数据/01~03/00_import.sql   ← 普通基础种子：角色权限、证书模板、工作流定义
docs/02-铺底基础数据/09-dev整库快照/        ← 含业务流水和密钥密文的整库演示快照
docs/03-运维脚本/01-清库重建（dev）.sql     ← 只清业务表、保留基础种子
                ↓ bash source/ssl_backend/db/build-from-docs.sh
db/schema.sql            全量建表（28 张，模块内带 DROP/CREATE）
db/reset.sql             DROP 全部表（连账号）
db/reset-keep-users.sql  清业务/运行期表，保留角色、权限、模板、流程定义和平台账号
db/init-key-admins.sql   平台级账号 admin + keyman1~5
db/data/init-dml.sql     普通种子：角色·权限·证书模板·流程定义/节点/跳转
```

**不要直接改产物**——下一次 `build-from-docs.sh` 会覆盖。

## 首次空库初始化

```bash
mysql -h <host> -u <user> -p -e \
  "CREATE DATABASE ssl_ca DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"

mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/schema.sql
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/data/init-dml.sql
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/init-key-admins.sql
```

应用启动**不执行 DDL**（`spring.sql.init.mode=never`），只做幂等播种与密钥自愈。

## 恢复整库演示快照

```bash
FULL_SNAPSHOT=1 MYSQL_PWD='***' bash source/ssl_backend/db/reset-dev-db.sh -y
```

快照源在 `docs/02-铺底基础数据/09-dev整库快照/`，包含当前 dev 库的账号、公司、CA、证书、申请单、审批流、消息、审计和 `ssl_key_vault` 密文。

该模式**不会清空磁盘密钥目录**。`ssl_key_vault` 密文依赖原 `store-dir/master.key`（公司域还依赖 `companies/{uscc}/master.key`）；换 KEK 或清空目录会导致历史私钥无法解密。

## 普通一键重建（dev）

```bash
MYSQL_PWD='***' bash source/ssl_backend/db/reset-dev-db.sh -y
# 建库 → reset.sql → schema.sql → data/init-dml.sql → init-key-admins.sql → 清空 store-dir
```

只清业务数据、保留基础种子和平台账号：

```bash
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < db/reset-keep-users.sql
```

## 硬约束

- **清库前必须备份**数据库和 `store-dir/master.key`；旧密文只认写入时的 KEK。
- 普通重建要同步清空 `source/ssl_backend/data/certs`，避免旧根 CA 份额文件被“5 份齐全”判据误命中。
- **保管人下拉依赖 5 个 KEY_ADMIN 平台账号**（`init-key-admins.sql`）；建公司时公司账号尚不存在，只能选择平台级保管人。
- 当前表结构无外键；结构改动后改 `docs/01-初始化DDL` 对应模块，重跑 `build-from-docs.sh`，并同步 `docs/00-开发文档/107-数据库表清单.md`。
- 当前基线是代码和 dev 库中真实存在的 28 张表；旧文档里的菜单、字典、系统参数、通知模板、定时任务等规划表尚未落地，不能再作为可执行建表脚本引用。
