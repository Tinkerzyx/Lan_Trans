# B5C2B2B1 在线保存/拒绝证据

## B5C2B2B1 新适配层在线保存/拒绝与重连（2026-12-01）

已核Issue79/PR80正式接收1c215b821bd27dada4cc26c2708e23dc1a5fcc43，精确CI46616409964双端及所有步骤success。继续B5C2B2B，先补在线文件证据B1，再B2接能力/listener就绪和不可变源选择；不因已有底层保存证明便直接启用按钮。

新增独立Python FileOracle，复用现有协议oracle的pack/parse/签名验证和cryptography，不调用产品文件codec/crypto，不导入用户未提交的tests/files。Python生成真实签名IPDict FILE offer，接收/认证Mac真实TCP请求、核UID/command/offer/fileID/offset，按请求key/packet IV逐字节发送17字节CTR流。仅临时身份、loopback、隔离目录；临时标记文件用于两测试进程阶段同步，保存前未见明确授权标记就收到TCP则失败。

Swift测试走真实已确认peer、原MessageCenter/runner、live adapter drain→metadata cache→ChatModel卡片→bound公开C API：Reject到state8；明确选择新临时目标Save到state5，落盘17字节与独立Python明文一致；第二合法offer保存到既有目标state7/error4，原内容不变且无.part。Stop/重新连接/重新确认身份后，以test-only helper重新Enable新的文件context，再从独立对端真实收存17字节；旧显示卡片及旧绑定动作不能操作新会话。

只新增测试及编译隔离的testEnableFiles帮手，不改变正式产品行为/原核wire或枚举。test helper在LANTRANS_ORIGINAL_CORE_TEST内，正式仍不Enable/广播能力/启用源选择/图片按钮。test-only Enable不代表能力协商通过，也不是Windows实机或GUI保存panel点击验收。原核到model的在线Save/Reject/Cancel/重连已由此检查覆盖，源选择授权/能力/listener就绪仍明确待B5C2B2B2。首次测试helper命名pending被已有SessionEvent局部变量遮蔽而编译失败，已改waitFileOffer，最终结果见追加。

已有legacy完整工作区hex early EOF/准备态/last-card和B4F现场补证边界保留，不跑/不称完整工作区全绿。用户三个tests/files修改不纳入，原92源/Windows/版本0.3.4不变；无用户客户端/生产Store/当前LAN/用户文件操作。不合并关闭发行。

下一Windows仅审独立oracle/实时adapter动作、保存落盘/防覆盖/重连及测试隔离/完整精确CI，Issue及对应PR双处回执，无需启动客户端或传文件。接收后Mac做B5C2B2B2能力/listener就绪与源选择授权，后续hex/目录图片/12E2/13F。

最终命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b1-integration-final.log，含全核心/真实文件/JSON/原独立聊天及新增在线Save/Reject/重连）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b1-default.log、/tmp/b5c2b2b1-package.log）；`git diff --check`通过。只测临时fixture，不启动正式应用；UI布局未改，本轮未重复离线渲染或已知hex失败的完整legacy文件工作区。
