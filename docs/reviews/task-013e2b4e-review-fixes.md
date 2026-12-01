# B4E P1/P2回修

## 13E2B4E 审阅阻塞修复（2026-11-30）

已独立核B4C CI46493060259与B4D CI46494035145各自完整SHA双端success；读取Windows Issue50/52回执：新增范围静态通过但整链未接收，继承PR47/49 P1及PR45 P2。故本B4E改为优先修审阅阻塞，不派实际启动/发送；不因CI绿宣称依赖接收。C1原精确重跑46485093283已success，不再旧称排队。基于B4D211d93b24ecd9ba0099683e095cc84a5a3527f00实施。

P1：新增不可变TrustBinding完整peer/ticket/fingerprint/address/port，随kind3事件进入TrustOffer/弹窗标识，再由ChatModel.confirm原样传SessionClient.trust(offer)。旧默认transport/mock用协议默认适配保留generation旧API；原核adapter的generation-only trust明确不授权。io执行时检查显示binding与当前proposal全量相等及显示fingerprint一致，旧A动作遇B直接拒绝且不pin/不激活/不因旧拒绝关闭B；真正nativeConfirm只使用offer中不可变peer/ticket/fingerprint，不再读取可替换当前提议构造确认参数。TrustOffer.id包含generation/peer/ticket/fingerprint，主线程已收到B时旧A也无法通过模型校验。

确定性Swift原适配层回归：独立Python peer生成的真实公钥DER只在测试中传入；主线程显示真实A后，用io.sync+LT_ICOfferPeer创建同peer新端点B，及另一peer同IPv4的新B两种情况。测试专用holdDrain防定时poll改写fixture，B已安装并将事件排主队列，但主线程仍停留当前stack未交付B；点击A接受，再io.sync排在trust后检查B native snapshot known0/configured0。随后恢复主循环交付B、新B可明确拒绝/断开，再正常连接/双向文字/回执/超时回归。测试hook仅LANTRANS_ORIGINAL_CORE_TEST编译，正式归档/应用无该配置。不是仅mock或仅native接口回归，也不只是跨generation隔离。

P2：保留现代帧校验/已配置端点冲突与来源保护，将32条_discovered容量判断移至LT_DReceive/presence通知及Discovery动作之后，缓存满只拒绝新的key交换缓存/请求，不挡512联系人presence。测试时钟原目录routePacket填满32后第33可见online，40秒更新name/away/last_seen、45秒依旧在线；第33 GETPUBKEY不产生答复/offer或自动确认，证明未扩容key缓存，旧源EXIT/配置冲突/45秒规则保留。

加强B4C独立Python oracle：逐新包断言完整BODY等于两轮中文emoji/LF或timeout draft，同包重试继续回执但只发一次对应入站正文，不重复推进轮次。修正实机准备文档入口顺序：先输入IPv4点Connect明确启动监听，只观察发现保持未确认，再核整指纹和后续文字。Windows只读材料/已占端口及指纹脚本入口仍以Issue52回执为准，不重新启动或运行脚本。

下一执行方Mac在新SHA/精确CI及Windows增量复审接收后，才固定candidate二进制hash并派实际B4F执行卡；当前不派客户端运行。默认构建未切换，hex文件能力缺口/附件目录图片、12E2替换采用回归与13F仍待。用户三个tests/files改动保留未纳入，无生产身份Store读取/实际LAN广播。

实际验证：`bash tools/check-ipmsg-core.sh`退出0（/tmp/b4e-core.log，全部旧核心及新增33联系人回归）；补name精确断言后独立编译运行PresenceTests退出0（/tmp/b4e-presence-final.log）。最终`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b4e-integration-verified.log，含同代次两种真实提议替换竞态/完整正文oracle）。`bash tools/check-original-core-ui.sh`与`bash tools/check-original-core-window.sh`退出0（/tmp/b4e-ui-final.log、/tmp/b4e-window-final.log）；旧ModelTests重编运行退出0（/tmp/b4e-model-final.log）。TrustOffer类型移至共享SessionTransport协议文件，避免独立smoke只编adapter时缺类型。`git diff --check`通过。未重跑文件hex缺口用例，沿B4C证据，不称工作区全部文件检查成功。
