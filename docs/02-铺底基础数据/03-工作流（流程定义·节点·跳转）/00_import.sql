-- 03-工作流（流程定义·节点·跳转）   铺底导入（同域内表间无外键，顺序仅为阅读方便）
-- 用法：本目录下执行  mysql --default-character-set=utf8mb4 库名 < 00_import.sql
SET NAMES utf8mb4;

SOURCE ./flow_definition.sql;
SOURCE ./flow_node.sql;
SOURCE ./flow_skip.sql;
