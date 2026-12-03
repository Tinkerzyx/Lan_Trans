# B5C2B1 文件元数据与卡片绑定

## B5C2B1 原核文件元数据到既有卡片（2026-11-30）

已核 Issue71/PR72 Windows正式接收完整710cc13fda393503beec5e8cc59a9d51e105a8e4；精确CI46600567930双端/所有步骤success。下一B5C2B拆分为可审增量，本次先交事件/卡片身份合同，不称完整附件UI或文件动作接通。

SessionEvent/FileCard增加不可变FileBinding（UI generation、native generation、完整peer、transfer），沿用现有卡片布局和有界100条集合。OriginalCoreTransport识别仅ready且选定peer的file_event，验证当前native运行态/代次，解析本地JSON后转既有kind11；元数据损坏则结束会话，不继续显示不确定卡片。JSON只是本地事件，不是wire。64位字段仅接受数字字符串并直接UInt64转换，不经Double；拒溢出/符号/指数/零ID，限制32KiB、名称4096UTF8字节/无NUL、state1..8、direction0..1（R1修正；原提交误写为1..2）及完成量<=total。

ChatModel只接收当前contact匹配的绑定；已有卡片若native generation/peer/transfer/UI generation绑定不同（包括变回unbound），拒绝更新。legacy事件仍使用nil绑定，原legacy接口与行为保持。正式adapter尚不调用FilesEnable/FileCommand，不协商远端文件能力，附件按钮保持关闭。下一B5C2B2才接不可变动作、明确保存/取消和能力/listener就绪；本轮没有把generation-only旧命令当新核授权入口。

测试在OriginalCoreIntegration增加离线合成metadata/card断言：UInt64.max、超过Double精度的total9007199254740993、中文/emoji保持，错误类型/溢出/格式/大小/旧native/peer/跨代次拒绝，以及同ID不同绑定不能改卡片、正确终态可更新。原独立Python对端继续真实Chat信任替换竞态/重试回执/重连/超时检查；新增文件卡片证据是合成事件，不声称真实native file_event到UI端到端、GUI点击或Windows实机文件互通。初次新增测试变量stale与既有信任fixture重名编译失败，已改名；最终结果见追加。

只用test身份、loopback与临时fixture，未启动用户客户端/生产Store/当前LAN。原92源/Windows/版本0.3.4不变，用户三个tests/files改动未纳入。legacy完整文件基线已有准备态/last-card/hex缺口保留，不以本轮模型检查替代。

下一Windows只审事件映射/64位解析、卡片绑定与legacy兼容、精确CI；在本Issue/PR双处回执，无需启动客户端/传文件。接收后owner=macOS继续B5C2B2，再hex/目录图片、12E2、13F；B4F独立Windows现场补证边界保留，不合并/关闭/发行。

实际命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 最终退出0（/tmp/b5c2b1-integration-final.log）；`bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 均退出0（对应 /tmp/b5c2b1-default.log、window.log、package.log）；`git diff --check`通过。窗口是离线NSHostingView渲染，未运行网络transport，不是实机点击证据。

`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh` 退出1（/tmp/b5c2b1-legacy-model.log）：前段Swift ModelTests、实际legacy聊天/重连和C11均PASS；随后已有用户修改的FilePeerTests在repeat-1的hex出站request读取报early EOF。保留已有hex支持缺口与失败，不删fixture、不纳入用户三项修改，也不称综合检查全通过。此轮只改Swift/本地事件，没有改legacy文件引擎或网络格式。

## B5C2B1R1 真实原核方向合同修正（2026-12-01）

Windows在Issue73/PR74审阅8380ef76bdbfb441e4c5a1aab456b0d40258c216发现P2并暂不接收：原MacFiles::State::event是receiving?0:1，CoreFileLane原样序列化，Swift误收1..2会把合法入站当坏metadata结束会话。精确CI46603091142虽双端成功，但原合成fixture同样写错，不是合同正确证据。本轮先回修，不进入B5C2B2。

解码器按既有native合同仅接受0=incoming、1=outgoing，保留UI outgoing=(direction==1)，不更改引擎枚举/wire/ABI。合成fixture改入站0，非法2；保留精确64位/peer/代次/绑定及错误输入覆盖。

新增同源跨语言回归：仅测试二进制DiscoveryPumpTests的fileEvent读取函数可把真实Facade V2 file_event JSON原文追加到测试输出。check-original-core-integration.sh先清空输出并运行完整check-ipmsg-core.sh，实际公共Offer/Save TCP测试产生JSON；再传路径给Swift集成测试，原文直接过生产OriginalFileMetadata.event及ChatModel。断言实际incoming0的pending/state2→progress/state3→saved/state5同完整绑定/17字节，实际outgoing1生成outgoing卡片。不是用decoder自身手写值产生“同源fixture”；新生成原文来自CoreFileLane/Facade的真实引擎事件。环境变量仅测试源使用，不是生产身份/能力覆盖；输出只在build下，未新增受版本控制build文件。

证据范围：原核实际loopback文件测试与Swift卡片边界在同一检查链内，以JSON回放连接；不是在线adapter文件事件泵到窗口的实时端到端，也不是GUI/Windows实机文件验收。附件按钮仍关闭，尚无FilesEnable/Command UI调用/能力协商；合成图和真实边界分开。原92源/Windows/版本0.3.4不变，用户三个tests/files改动保留。已有hex/legacy综合early EOF失败未修、不报全绿。

下一Windows复审R1新完整SHA及精确CI，反馈同时放本Issue/对应PR。仅审代码/CI，无需启动客户端或发文件；接收后Mac才继续B5C2B2明确动作/保存取消/能力/listener就绪，再hex/目录图片/12E2/13F，不合并/关闭/发行。实际最终命令结果见追加。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b1r1-integration.log），内部完整check-ipmsg-core.sh和实际Offer/Save TCP→原JSON输出、Swift回放边界、原独立Python聊天全通过。`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b1r1-default.log、/tmp/b5c2b1r1-package.log）；`git diff --check`通过。本轮未重跑已知hex失败的legacy综合文件用例，失败边界保持。
