# B5C2B2A 卡片动作绑定

## B5C2B2A 不可变卡片动作与公开取消（2026-12-01）

已独立核Issue77/PR78：Windows正式接收442eec369de24d0851f76b7f9b618f3e95f7867c，精确CI46611819190双端success。R1方向P2及R2预算收口，继续B5C2B2首个可审增量；旧PR74拒收/10分钟超时历史保留。

SessionClient增加显式FileBinding动作方法，默认拒绝、绝不降级到旧generation-only接口。OriginalCoreTransport在串行io上缓存最近100条原核文件metadata（先更新缓存再emit），命令只接受当前ready/handle、UI代次、native运行态代次、选定完整peer、同transfer缓存绑定，以及有效活动状态。Save/Reject只能入站direction0/state2，Cancel限state1..3；转公开LT_ICFileCommand并保留完整uint64和UTF8路径长度，错误输出0。Stop释放handle并清事件缓存。原generation-only文件方法仍不授权新核。

ChatModel新增带FileCard快照的动作，复核当前代次/同ID完整binding；ID-only不能操作bound卡片，当前状态不再pending则Save/Reject拒绝，终态/断开拒绝。LanTrans既有卡片的保存、拒绝、取消按钮传快照，NSSavePanel回调保留打开时的FileCard，不按回调时的新ID/新绑定推断授权。原引擎继续检查不覆盖/路径/请求。legacy nil绑定仍走既有接口，无新native ABI/wire格式。

测试两层：synthetic BoundFileClient验证明确选定目标传完整绑定/路径，未选择无动作、同ID换native绑定后旧panel不能保存、ID-only不降级、状态/断开拒绝以及Cancel路由；真实test-only enable/publicOffer产生原核file_event→adapter缓存→model卡片，错误UI/native/peer/ID绑定均输出0拒绝且邀请保持state1，正确卡片Cancel走正式公开C API并回state6，终态重复拒绝。Python对端只认证并忽略此测试邀请，不打开TCP/不取文件；保留独立密码学聊天回归及R1真实JSON回放。

本轮实际完整集成检查退出0（/tmp/b5c2b2a-integration.log，含全check-ipmsg-core与公开Offer/Save TCP/JSON/聊天及新增动作）；直接以check-macos-app.sh同编译参数重编运行legacy ModelTests退出0，链接既有build/macos-app-test/libLanTransSession.a，不声称重建/通过完整legacy文件基线。其已知用户hex early EOF/准备态/last-card缺口保持。本轮不运行已知失败的完整文件工作区，用户三项tests/files不纳入。

范围：已连卡片动作与新核命令入口，生产仍不调用FilesEnable、不声明远端能力，源文件选择/图片入口不启用。只有test-only函数可本地Enable/Offer且测试归档限制loopback；正式无测试身份/端口/能力覆盖。真实Cancel证明在线原事件泵→卡片→命令，Save/Reject在本轮是模型路由/状态证据，真实新adapter正向Save/Reject及现场GUI尚待；底层公开Save字节流仍按B5C2A证据。下一B5C2B2B接能力/listener就绪、明确源文件选择的不可变会话绑定、在线保存/拒绝与重连，再hex/目录图片/12E2/13F。原92源/Windows/版本0.3.4不变，无用户客户端/生产Store/当前LAN/用户文件操作，B4F补证边界保持。

下一Windows审完整新SHA的动作快照/队列状态/取消及legacy兼容、测试边界和精确CI，在本Issue和对应PR双处回执。只静态审阅/CI，无需启动客户端或传文件；接收后Mac继续B5C2B2B，不合并/关闭/发行。正式包检查结果见追加。

最终 `bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 均退出0（/tmp/b5c2b2a-default.log、window.log、package.log）；`git diff --check`通过。窗口检查是无transport离线NSHostingView，不冒称实际GUI操作。legacy ModelTests实际命令：`xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_GUI_TEST -import-objc-header tests/session/SessionTest.h macos/SessionTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/ModelTests.swift build/macos-app-test/libLanTransSession.a -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/macos-app-test/model-tests`，随后 `build/macos-app-test/model-tests` 退出0。
