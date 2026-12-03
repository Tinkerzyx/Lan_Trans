# LanTrans 13A 源码基线回执

状态：Windows已静态接收13A基线；合流前文档勘误已补，PR尚未合并。负责人Mac开发端；交接Windows审阅端。父任务GitHub #1。基础提交d89c3a2，分支codex/task-013a-source；最终提交和PR以GitHub记录为准。

## 交付

原样导入upstream/ipmessenger-macos共92个文件3170721字节，来源、完整BSD许可、逐文件哈希和九类模块复用清单见docs/references/ipmessenger-macos-source.md及相邻文件。官方下载的gzip包与用户tar解包后的全部文件路径和内容哈希一致。没有添加本机签名配置或构建输出。

## 实际验证

执行git状态/分支/日志核对，Python tarfile检查归档成员路径与链接并按字节导入；urllib下载官方包后按文件SHA256及路径集合比对，equal=true，双方92文件。用户tar哈希b000308bd29b6ff9f30bd86dbc26ccd8e7ce33e4dec4d6bb367be8e620c4c070；官方gzip哈希5b91868c32a0339ee20fc904859b5ab3fae961c667688875e022c4163ed2ffa2。浏览器读取官方许可成功，浏览工具不支持gzip内容显示后使用普通HTTPS下载做文件核验。

导入后逐文件核验和完整树文件集合核验通过。Mac复核git diff --check d89c3a2...HEAD -- docs退出0；全量差异检查退出2，仅有原始上游.gitignore:54、AppControl.m:140、Config.m:536/600四处既有空白诊断，保留上游原貌。此前笼统写检查通过的表述在此更正，不将全量记为通过。未运行应用/构建/网络互通测试。VERSION.txt仍0.3.4。原有三个tests/files修改未进入本任务提交。

## 尚待后续验证

Sparkle实际解析版本/完整许可及Acknowledgement.pdf内逐项附带条款在13B依赖与构建阶段核对，发布前收口；本轮不宣称第三方分发材料全部齐备。原Xcode工程可构建性与现代LanTrans互通都未验证。源码来源可追溯不等于可直接替换生产引擎。

## Windows接手范围

只审阅13A PR：原始树与哈希记录、许可来源、模块复用表及Windows路径未改变。反馈格式LanTrans/13A：接收或具体需改项、审阅源码SHA、下一任务13B。不要求重跑Windows构建、启动应用、发送文件或修改任务12实现。反馈在本仓库Issue/PR，避免使用其他仓库邮箱。

下一步：13B先核对现有Xcode/SDK与依赖，形成可复现的arm64独立构建。缺完整Xcode时记录具体条件，不冒称构建成功，不自动安装或切换系统工具链。


## Windows接收反馈

[PR#3审阅](https://github.com/Tinkerzyx/Lan_Trans/pull/3)对应a589cff，接收来源、原样源码、许可记录和复用基线。Windows对PR树、其本机gzip归档及清单三方核对92文件/3170721字节全部匹配；其gzip哈希与官方记录相同。文档状态和diff范围两项勘误已补；第三方材料、构建及互通仍待后续。
