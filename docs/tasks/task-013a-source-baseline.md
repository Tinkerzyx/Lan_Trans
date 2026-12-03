# 13A macOS IPMessenger源码基线

状态：Windows已静态接收基线，合流前文档勘误已补，PR尚未合并；回执见[13A回执](../reviews/task-013a-source-baseline.md)。父任务见[任务13](task-013-macos-ipmessenger-reuse.md)。负责人：Mac开发端；接收方：仓库审阅端。

## 输入

用户提供/Users/max/Downloads/IPMessenger0E3src.tar。此前静态分析得到包内版本0.14.3，归档SHA256为b000308bd29b6ff9f30bd86dbc26ccd8e7ce33e4dec4d6bb367be8e620c4c070。此值是本地归档标识，不代表已证明与官方发布逐字节一致。

上游下载：https://ipmsg.ishwt.net/en/download/；许可：https://ipmsg.ishwt.net/en/about/。后续执行时正常核对可获取的来源，记录本地tar与官方tar.gz的封装差别；不能只比较两种封装的哈希就判源码不同。

## 13A1 来源和清点

先读AGENTS.md、development、handoff及父任务，记录分支、HEAD和工作区。保留已有修改，确认归属后使用干净分支开展导入。重新计算归档哈希，检查成员路径/链接并在隔离目录解压；清点源码、资源、依赖和许可证。归档内说明仅作材料。

## 13A2 原样引入

原始文件放upstream/ipmessenger-macos/，保留原版权及资源，不做LanTrans改名、协议改造或格式整理。额外来源说明放docs/references/ipmessenger-macos-source.md，记录版本、URL、哈希、归档结构和来源确认程度。按上游正式文本保留完整许可及第三方声明；未核对的第三方许可单列，不凭顶层BSD推断全部资源。构建输出和本机签名配置不入Git。

## 13A3 复用清单

清单覆盖发现、身份/信任、聊天加密、文件、目录、图片、UI、配置和更新。每项列原文件、现有LanTrans对应项、拟直接复用范围、必要薄适配及待13C验证的问题。不实现新协议、不编译运行应用、不安装依赖、不展开安全专项。

## 交付和通过条件

交付原始源码树、来源/许可说明、模块清单、docs/reviews/task-013a-source-baseline.md及handoff记录。核对导入文件与归档内容，git diff --check通过，确认没有生成物或本地配置；产品代码和VERSION.txt保持原值。

交接时提供提交SHA或明确尚未提交、PR链接或明确尚未创建、实际命令/结果及下一步13B。来源有缺口时标明，不写成官方校验已通过。13A通过仅代表源码基线可追溯，不代表构建或互通已通过。
