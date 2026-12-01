# B5B2 附件路由与统一Stop

## B5B2 原核附件路由与停止归属（2026-11-30）

在B5B1完整63994630d1f34c09cc17b207efa40235c0443e8f基础继续；本轮末Issue61/63暂无正式review，不称已验收。新增CoreFileLane由目录串行拥有，借同provider已明确pin的fileKeys、CoreFileHost及既有MacFiles Engine，唯一peer/唯一context/原TCP借fd；不使用旧Session网络循环。暂仅test archive可调用EnableFiles/FileCommand以验证，正式公共Start/Swift UI不激活附件、不修改chat-only能力声明。

目录enable前确认Chat lane存在/固定peer端点，预留64包预算再建单文件lane。真实原收包先匹配已配置来源端点及filePeer，IP2由既有文件引擎检查FILE并按既有签名/UID/重放规则处理，非附件仍回Chat；无配置peer不能启用。operation1/2/3/4映射旧Offer/Save/Cancel/Reject，显式path长度<=4096/NUL拒绝、transfer非零；outgoing只用低63位，incoming保存/拒绝保留高位64位ID，不能截断。命令复制后入原64条/1MiB文件runner队列，无同步磁盘/网络调用到coreQueue。

文件UDP不再从新Host直接sendto：新增Host.sendDatagram，legacy适配保持原fd直发，新CoreHost复制到64包/1MiB bounded queue并保留原10秒待发期；目录为这固定最大队列预留预算（enable时保守room64），与control/Chat共享128包/4MiB限制，文件worker不反向等目录。原MessageCenter pump在file/control/Chat间轮询、同socket发送，EAGAIN保留原wire租约/过期丢弃、系统send不是送达。复用原文件引擎offer重发/ACK，不新造重试协议。

文件host metadata队列在目录tick最多取128条，经可选coreFileEvent传不可变字典→固定Subscription异步准入→Facade V2 kind7/code=file_event/text=本地JSON/peer68字节。generation/transfer/total/completed为十进制字符串保留uint64，state/direction/attribute/error为整数，name为UTF8，不含路径/正文/密钥。此JSON是本地UI事件，不是wire字段；V1/V2结构尺寸不变。测试初次误用NSString unsignedLongLongValue导致异常，已改C++stoull完整64位转换并通过。Swift UI尚不消费kind7，附件按钮仍关闭，下一阶段再公开正式命令与UI。

Facade关闭顺序实际调整为关回调准入/推进代次→runtime stopAndWait（原UDP worker/pump停止）→directory.stopFiles取消/join真实文件runner、释放fileKeys→尽力EXIT→原shutdown关UDP/TCP→目录Chat/Store释放。Engine不再能在fd/key释放后运行；晚旧subscription被既有代次拒绝。File lane单独fail时停止并清队列/租约在后续验证丢弃，原TCP listener由Facade最终Stop释放，不为失败lane重开上下文。生产激活暂未开放。

实际 `bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b2-core-verified.log），扩充DiscoveryPumpTests：原Facade未确认enable拒绝并回滚TCP、确认后唯一文件lane/第二次BUSY、明确选择临时fixture→metadata64位ID77→原UDP泵实际加密offer由独立peer key打开验证FILE、原Cancel回传state6；独立peer构造既有SealFile入站offer经真实原UDP→file路由→state2保留高位transfer、实际ACK、明确Reject回传state8；活动offer下Stop/join。追加TCP释放断言后独立重编运行DiscoveryPumpTests退出0（/tmp/b5b2-facade-final.log），Stop后原UDP和TCP端口可重新绑定。新CoreFileHost测试确认UDP复制/64队列溢出fail-closed；全旧Chat/发现/监听/providers/回调预算保持，原92源/nm测试隔离保持。

legacy test app构建退出0（/tmp/b5b2-legacy.log）；基于上一阶段临时按文件名匹配进度的诊断副本，首次运行在初始canOfferFile断言失败，未得确切原因，不隐瞒或称其通过。增加READY-FILE诊断、未改产品源码再次编译运行独立Python完整既有文件基线退出0（/tmp/b5b2-files-diagnostic2.log，20交替/大文件/错授权/取消重连），初次准备态失败单列待追踪，不以重跑掩盖。未修改/纳入用户三个tests/files改动，hex缺口仍在；未重跑未修改的完整工作区文件用例，不宣称全通过。

`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5b2-default.log、/tmp/b5b2-package.log），默认新核正式包无LT_MS/测试符号，只有本地构建/回环fixture，无用户应用/实际Store/LAN/文件发送。git diff --check通过，版本/Windows/上游原92源保持。

本增量已可交Windows审核：B5C之前不开放附件。下一Mac B5C公开有代次/peer绑定的文件控制及Swift卡片/授权保存取消，完成真实文件字节回环和hex支持，再目录图片/12E2/13F；对首次legacy准备态失败与既有last卡片竞态保留跟踪。Windows本轮只审所有权/预算/本地事件合同/测试边界及同SHA CI，Issue/PR双处回执，不需实机操作。

最终补充：新Host文件wire过期与原目录租约统一使用CLOCK_MONOTONIC毫秒，避免不同steady_clock epoch混用。空名称错误事件显式编码为空字符串，并新增缺失fixture源返回state7/空name回归。最终全核心/正式包检查见下次追加日志；无实际TCP文件字节传输或产品附件验收声明。

最终命令结果：`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b2-core-final3.log，最终CLOCK_MONOTONIC/空name错误回归在内）；`bash tools/build-macos-app.sh production`与`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5b2-default-verified.log、/tmp/b5b2-package-verified.log）。前述失败与诊断对照均保留，不把工作区完整文件测试写成全绿。已到Windows代码审阅交接点，停止继续附件公开API/UI开发，等待本增量复审与CI。
