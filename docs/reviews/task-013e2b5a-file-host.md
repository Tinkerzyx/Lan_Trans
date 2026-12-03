# B5A 复用附件引擎宿主桥

## B5A 附件引擎宿主桥（2026-11-30）

基于B4G e05ed7562ef075a775d63b62a31a8a9d7fd190eb开始附件复用，不另写文件密码学或传输流。MacFiles原先直接借旧Worker事件/stop/generation/nextTransfer/options，现提取内部C++ Host契约、原Command搬到独立MacFileCommands.h，原类型/字段/语义不变。旧Worker通过独立MacFilesSession.cpp适配（所有旧构建入口加入该源），旧Engine构造函数保持兼容；独立Core只编译同MacFiles.cpp+既有FileWire，不链接旧Session网络循环/Worker实现。Engine可借Host或由legacy适配构造拥有Host；声明顺序保证runner先join、State/描述符/cryptor释放、最后ownedHost释放。借Host/keys必须活过Engine。

新增CoreFileHost内部宿主桥：不可变非零generation，原收包transfer号单调CAS分配/不回绕，原引擎仍负责grant/fileID/状态；不建立第二身份/Store/重试。metadata复制入128条/32KiB bounded queue，名称<=256/已完成<=总字节/状态与方向校验，超额fail-closed；cancel同步关准入，Engine析构join后才能销毁Host/密钥。这里只含文件元数据，不存路径或文件正文，不新增公开C ABI。旧Session适配继续原fileEvent/stop/nextTransfer和test-only loopback行为。

本阶段不启用附件：新Host尚未由Facade/目录/Providers拥有，尚未接同Store密钥/原TCP单监听/授权收包到Host事件；不是已可发送文件。现MacFiles仍有自己的listener，不能直接为每peer实例化以争用2425，下一B5B需明确共享listener与原worker所有权、借用同Store/已确认peerkey，原回调生命周期与UDP目的地预算。Capabilities与UI附件按钮保持关闭，hex能力缺口未动。

实际测试：bash tools/check-ipmsg-core.sh退出0（/tmp/b5a-core.log），全部旧核心/原socket回环保持，新FileHostTests用真实原文件runner+CoreFileHost、supported=false验证在磁盘/网络前明确失败、metadata代次/复制/128准入、cancel拒late事件、Engine析构join以及未start时65命令容量fail-closed。CAS小修后独立重编运行FileHostTests退出0。链接检查无legacy Worker/MS依赖。原92源/窗口测试符号门槛保持。

bash tools/build-macos-app.sh test退出0（/tmp/b5a-legacy.log）。用此前从Git已提交版本导出的/tmp/lantrans-b4c-clean-tests/tests/files/FileIntegration.swift/FilePeerTests.py对新legacy归档编译运行（/tmp/b5a-files.log）退出0：20交替/17字节至64MiB双向、错误授权/FI/签名/身份/重放/offset拒绝、.part清理/不覆盖、取消/重连/恢复。没有覆盖用户三个未提交tests/files改动，不能写工作区额外hex测试通过。旧file sanitizer/CLI/session生命周期构建列表同步接适配源，但本轮未执行完整sanitizer/CLI长回归，交精确CI对应检查。git diff --check通过。

下一Mac B5B原单TCP监听/worker与provider-owned key上下文接线，再B5C明确授权取消/普通文件UI、目录图片；Windows本轮代码审阅新Host/析构顺序/legacy兼容/预算及同SHA CI，Issue/PR双处反馈，不需客户端操作或发送。默认新核仍仅发现/文字，未发行，版本/Windows/上游原92源不动；B4F独立Windows补证、hex/12E2/13F继续保留。
