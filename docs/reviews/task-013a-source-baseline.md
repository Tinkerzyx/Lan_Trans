# LanTrans 13A 源码基线回执

状态：Mac执行完成，待仓库审阅。负责人Mac开发端；交接Windows审阅端。父任务GitHub #1。基础提交d89c3a2，分支codex/task-013a-source；最终提交和PR以GitHub记录为准。

## 交付

原样导入upstream/ipmessenger-macos共92个文件3170721字节，来源、完整BSD许可、逐文件哈希和九类模块复用清单见docs/references/ipmessenger-macos-source.md及相邻文件。官方下载的gzip包与用户tar解包后的全部文件路径和内容哈希一致。没有添加本机签名配置或构建输出。

## 实际验证

执行git状态/分支/日志核对，Python tarfile检查归档成员路径与链接并按字节导入；urllib下载官方包后按文件SHA256及路径集合比对，equal=true，双方92文件。用户tar哈希b000308bd29b6ff9f30bd86dbc26ccd8e7ce33e4dec4d6bb367be8e620c4c070；官方gzip哈希5b91868c32a0339ee20fc904859b5ab3fae961c667688875e022c4163ed2ffa2。浏览器读取官方许可成功，浏览工具不支持gzip内容显示后使用普通HTTPS下载做文件核验。

导入后逐文件核验、完整树文件集合核验和git diff --check均通过。保留上游原有的空白格式；原样快照的既有空白警告不作为改写源文件的理由。未运行应用/构建/网络互通测试。VERSION.txt仍0.3.4。原有三个tests/files修改未进入本任务提交。

## 尚待后续验证

Sparkle实际解析版本/完整许可及Acknowledgement.pdf内逐项附带条款在13B依赖与构建阶段核对，发布前收口；本轮不宣称第三方分发材料全部齐备。原Xcode工程可构建性与现代LanTrans互通都未验证。源码来源可追溯不等于可直接替换生产引擎。

## Windows接手范围

只审阅13A PR：原始树与哈希记录、许可来源、模块复用表及Windows路径未改变。反馈格式LanTrans/13A：接收或具体需改项、审阅源码SHA、下一任务13B。不要求重跑Windows构建、启动应用、发送文件或修改任务12实现。反馈在本仓库Issue/PR，避免使用其他仓库邮箱。

下一步：13B先核对现有Xcode/SDK与依赖，形成可复现的arm64独立构建。缺完整Xcode时记录具体条件，不冒称构建成功，不自动安装或切换系统工具链。
