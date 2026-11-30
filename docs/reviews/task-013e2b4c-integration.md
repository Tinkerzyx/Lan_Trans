# B4C 原核Swift集成验证

## 13E2B4C 原核Swift端到端与文件失败定位（2026-11-30）

以B4B完整9d3f3c7dc7f54d3c06a04bdd37c27a6d95f633db为base；未核正式验收，依赖PR未合并。新增LANTRANS_ORIGINAL_CORE_TEST分支仅在独立Swift测试二进制启用，使用既有test archive/CoreTesting的Prepare/loopback/公告目标；正式候选仍走真实Prepare/固定2425，不导入测试header/读取测试参数。无新增生产身份或端口override，未启动实际用户应用/读取生产Store或广播LAN。

OriginalCoreIntegration将真实ChatModel→OriginalCoreTransport→原Facade/MessageCenter单socket/runtime→独立Python密码学对端连通，测试两轮UTF8/LF发送/真实回执，首次不ACK等待同密文重发，独立对端重复正文只显示一次；断开重连同Store公钥保持，但已pin仍需新票据明确确认；旧trust offer不能拒绝新代次；第三条不回执，实际10秒超时恢复draft；presence上线及断开清空；最后另连明确拒绝不ready。测试只是无窗口模型/真实UDP loopback，不是截图UI或Windows实体互通。新增check-original-core-integration.sh并接同SHA CI。

文件失败已定位：临时/tmp/lantrans-b4c-clean-tests从git HEAD导出已提交FileIntegration.swift/FilePeerTests.py，复用当前Swift模型和既有test静态库编译file-clean-b4c，完整已提交文件基线退出0（/tmp/b4c-clean-files.log，20交替/大文件/错误授权/恢复等通过）。原工作区完整check-macos-files.sh复跑仍early EOF，首轮base64/0byte成功，第二轮repeat-1使用用户新增encoding=hex；当前MacFiles.cpp parseLegacyRequest明确要求suite0x41900004并base64解码，不支持0x40900004 hex，因此拒绝新fixture。属于新增测试要求暴露旧文件实现能力缺口，不是B4新transport回归；未改/丢弃/纳入用户三个tests/files改动，也未放宽认证校验。后续文件任务需复用已有codec补hex并保持负向向量，不能写整套工作区文件检查已通过。

下一Mac B4D：审阅依赖/精确CI收口，补候选实际窗口/联系人选择/有界实机执行准备，再决定默认构建切换；尚未将默认应用换核。文件目录图片/hex缺口、12E2替换回归、13F仍待。Windows本轮只审实现/测试证据与同SHA CI，Issue/PR双处反馈完整SHA/base/范围/结论/下一方，无需客户端操作。

实际结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b4c-integration-final.log）；`bash tools/check-original-core-ui.sh`退出0（/tmp/b4c-production.log），正式候选构建/无网络smoke保持；clean文件对照退出0，工作区文件新增hex复跑退出1且定位见上。git diff --check通过。未改原内核C代码/Chat协议，未重复全核心回归；新同SHA CI待核。
