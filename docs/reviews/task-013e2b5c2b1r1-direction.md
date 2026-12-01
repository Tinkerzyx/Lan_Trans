# B5C2B1R1 入站方向合同修正

## B5C2B1R1 真实原核方向合同修正（2026-12-01）

Windows在Issue73/PR74审阅8380ef76bdbfb441e4c5a1aab456b0d40258c216发现P2并暂不接收：原MacFiles::State::event是receiving?0:1，CoreFileLane原样序列化，Swift误收1..2会把合法入站当坏metadata结束会话。精确CI46603091142虽双端成功，但原合成fixture同样写错，不是合同正确证据。本轮先回修，不进入B5C2B2。

解码器按既有native合同仅接受0=incoming、1=outgoing，保留UI outgoing=(direction==1)，不更改引擎枚举/wire/ABI。合成fixture改入站0，非法2；保留精确64位/peer/代次/绑定及错误输入覆盖。

新增同源跨语言回归：仅测试二进制DiscoveryPumpTests的fileEvent读取函数可把真实Facade V2 file_event JSON原文追加到测试输出。check-original-core-integration.sh先清空输出并运行完整check-ipmsg-core.sh，实际公共Offer/Save TCP测试产生JSON；再传路径给Swift集成测试，原文直接过生产OriginalFileMetadata.event及ChatModel。断言实际incoming0的pending/state2→progress/state3→saved/state5同完整绑定/17字节，实际outgoing1生成outgoing卡片。不是用decoder自身手写值产生“同源fixture”；新生成原文来自CoreFileLane/Facade的真实引擎事件。环境变量仅测试源使用，不是生产身份/能力覆盖；输出只在build下，未新增受版本控制build文件。

证据范围：原核实际loopback文件测试与Swift卡片边界在同一检查链内，以JSON回放连接；不是在线adapter文件事件泵到窗口的实时端到端，也不是GUI/Windows实机文件验收。附件按钮仍关闭，尚无FilesEnable/Command UI调用/能力协商；合成图和真实边界分开。原92源/Windows/版本0.3.4不变，用户三个tests/files改动保留。已有hex/legacy综合early EOF失败未修、不报全绿。

下一Windows复审R1新完整SHA及精确CI，反馈同时放本Issue/对应PR。仅审代码/CI，无需启动客户端或发文件；接收后Mac才继续B5C2B2明确动作/保存取消/能力/listener就绪，再hex/目录图片/12E2/13F，不合并/关闭/发行。实际最终命令结果见追加。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b1r1-integration.log），内部完整check-ipmsg-core.sh和实际Offer/Save TCP→原JSON输出、Swift回放边界、原独立Python聊天全通过。`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b1r1-default.log、/tmp/b5c2b1r1-package.log）；`git diff --check`通过。本轮未重跑已知hex失败的legacy综合文件用例，失败边界保持。
