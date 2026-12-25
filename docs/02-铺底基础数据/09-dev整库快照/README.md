# dev 整库演示快照

本目录是 2026-12-25 从当前 dev 库 `ssl_ca` 反向导出的**逻辑快照**，用于把演示环境一次性恢复到现有数据状态，不是生产初始化脚本。

## 文件

- `schema.sql`：28 张实际表的 DDL，包含 `DROP TABLE IF EXISTS` / `CREATE TABLE`。
- `data.sql`：全量数据，包含账号哈希、公司、CA、证书、申请单、审批流、消息、审计、门限份额绑定和密钥保险库密文。
- `inventory.tsv`：导出时的表清单、估算行数和表注释。

## 恢复方式

在 `source/ssl_backend` 下执行：

```bash
FULL_SNAPSHOT=1 MYSQL_PWD='***' bash db/reset-dev-db.sh -y
```

也可以手工导入：

```bash
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < schema.sql
mysql --default-character-set=utf8mb4 -h <host> -u <user> -p ssl_ca < data.sql
```

## 密钥目录不能清

`ssl_key_vault` 中保存的是密文，解密依赖原 `SSL_STORE_DIR/master.key`（公司域还依赖 `companies/{uscc}/master.key`）。恢复本快照时：

- 不要清空 `source/ssl_backend/data/certs/`；
- 不要更换 `SSL_STORE_DIR` 或使用另一套 KEK；
- 否则历史证书私钥、API 凭证等密文会出现 `BadPaddingException`，无法解密。

可再生的 TSA、审计签名密钥可按项目约定删除对应保险库记录后重建，但 SUB_CA、API 客户端等密钥必须找回原 KEK。

## 与普通铺底种子的区别

普通空库初始化只导入角色、权限、证书模板、流程定义和平台账号，随后由系统运行期生成 CA 与密钥。本快照包含业务流水和运行期密钥数据，仅适合本机/演示库复制。
