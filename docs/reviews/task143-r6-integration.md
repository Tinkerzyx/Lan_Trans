# TASK143-R6I 双端诊断整合与实测准备

Windows来源 `3c69a009f079b60bb61ae6a076123a9d13425ef9`，回执143#7385244023。Mac逐一审阅13文件，无阻塞意见：系统调用外只持短锁、恢复GetLastError、保留FlushFileBuffers/失败条件、新日志仅数字、暂停宏仅测试DLL。Windows执行结果来自对方回执，不冒称Mac运行Windows二进制。

整合分支 `codex/task143-r6-integrated-diagnostics` 承接尚未合main的PR146/147目录修复、Mac紧凑UI及category203（来源2085c253631e08c3fde8d07122d5de2fefcf2609 / 2b9552fd072fe6ec50797e2d9850ea77c8f06ae8）、Windows category25/26，以及main已生效的本地验收/最终一次CI规则。Windows13文件与源提交无差异。各平台保留自己的系统调用实现，只对齐offer/request定位合同，不额外抽造网络层。

Mac整合后命令：

```
LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-original-core-integration.sh
bash tools/build-macos-original-core-app.sh candidate
codesign --verify --strict build/macos-original-core-app/LanTrans.app
git diff --check
```

完整核心/Swift/独立peer回归exit0，日志/tmp/lantrans-r6-integrated-check.log，含目录、取消恢复、四图、聊天、128MiB背压及日志导出。合成快照idle11377/tickgap2/pending9684/offset23084/payload32768/producer0/writable0/dropped0；它不是旧现场根因证据。候选包结果见最终回执。VERSION仍0.3.4，未换当前客户端。

## R6I-W 下一owner：Windows

1. 拉最终交接完整整合HEAD，复审Mac发送快照/UI，核13个Windows文件仍与R6W相同。
2. 本地构建同HEAD，运行tests/receive-io.ps1、tests/transfer-journal.ps1及本批相关目录回归；记录命令、结果、未测边界，不以父提交已通过代替整合核验。
3. 回完整源码SHA、本地候选EXE/DLL hash及INTEGRATION_ACCEPTED。本地测试完成后正常换测试实例，另回DEVICE_READY：新运行hash/session/PID/path（路径留本机）。旧READY不能沿用。

反馈整合PR和Issue143，汇总116。Mac核验后准备同SHA本地包，再给用户操作卡。旧146/147被本PR承接，当前不关闭/合并。无ci:full或dispatch；双方本地整合与交互验收后，才main融合和最终一次CI。

## 用户操作卡：待双方DEVICE_READY后才执行

只做一次Mac→Windows此前失败的同一目录，Windows选择全新空目标，不点旧失败卡。成功需双端终态和实际磁盘树/内容核验一致，100%不代替保存。失败立即留当次offer/request/session日志与Windows历史，核203和25/26，不重启/清缓存/反复重发。当前用户无需操作，旧R6反向仍FAIL，不宣称诊断交付已修现场故障。
