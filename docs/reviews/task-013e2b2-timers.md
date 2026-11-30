# 13E2B2-R3 原重试及附件过期定时器

交接标识：`Tinkerzyx/Lan_Trans::13E2B2-R3::WINDOWS-REVIEW`。对象Windows代码审阅端，状态本机实现/检查完成、待本增量审阅及精确CI。基线R2 `d01638eb6845b7c4c6f559ae63a36f03cf44feb2`，Issue #28 / PR #29：Windows静态无阻塞项，唯一CI条件已由Mac独立核对 [46439783889](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46439783889) 同SHA两job success满足。新完整SHA/Issue/PR由发布正文固定，尚不代表依赖PR已合并。

## 实际代码

LTIPRuntime继续用原R1系统dispatch source队列，增加可取消LTIPTimer句柄支持周期和单次任务，不启动NSRunLoop/主队列。原RetryInfo.retryTimer、SendAttachment.trashTimer在派生头文件改持该句柄，保留原userInfo/isValid/invalidate使用语义，不增公共C ABI。定时器与原延迟发现共享64个pending/executing槽，worker仍独立16个；定时器间隔必须有限、正数且不超过24小时，原发现scheduleAfter仍限60秒。

invalidate立即关闭句柄准入，至多投递一次串行取消；不在旧sendList/attachList锁内等待队列（SendAttachment.dealloc也会invalidate），避免过期回调和对象释放互锁。已进入的回调允许完成，Stop才是执行完成屏障。执行/异常/取消/Stop统一幂等finish，清work、handler并释放槽；重复tick继续保留一个槽，无递归dispatch_after积压。Stop使所有外持句柄失效，原R1/R2完成顺序保持。

原sendMessage通过实例helper登记retry，仍0.75秒、最多3次重发，第4次到期按原耗尽分支终止。原IPMSG_RECVMSG收包分支仍按原RetryInfo键匹配移除，直接invalidate，不经主队列。重复包号/对端键替换时先取消旧句柄，旧tick不得处理新记录；ACK先于句柄发布时不会重新插入待重试记录。登记失败移除本记录并明确报告retry_timer_rejected，不能静默留下永不触发的retry或移除已替换的另一记录。

附件原24小时过期删除逻辑转到同一runtime helper，保留原记录删除和变化通知，通知改会话宿主；显式移除/最后接收人移除也取消句柄，外部仍持附件对象时不占槽到24小时。Stop在任务屏障后清sendList/attachList。当前发送带附件的消息在文件系统元数据读取前明确attachments_not_ready；R2连接/下载门槛保持，不借定时器迁移启用未适配旧明文文件通道。过期helper和记录生命周期已测，不是文件发送/下载功能已交。

原92文件未改，以上只在build派生补丁；Windows、VERSION.txt、现LanTrans UI/旧MacSession未改。正式Start继续NOT_READY。

## 实际验证

`bash tools/check-ipmsg-core.sh`退出0。新增TimerTests链接正式archive，不运行主RunLoop、不调用生产Prepare或读用户Store：

- 周期tick三次自取消、key不变，后续观察无额外tick；64/65与发现任务共享上限，24小时合法；Stop失效所有外持句柄并归还槽。
- 已执行回调被测试信号阻塞，invalidate立即返回，Stop仍等待回调结束，归零后才返回。
- 离线子类仅截获sendTo，实际原sendMessage/retryMessage按0.75秒执行三重试后耗尽，总4次截获；原合成v1 RECVMSG字节经实际解析器取消匹配timer，观察超过下一次0.75秒仍无重发。不是实际发送、认证或双机互通证据。
- 重复键旧timer不可重发新记录；阻塞实际调度队列后让ACK先于登记发布，晚发布不恢复记录；64槽满时实际sendMessage明确拒绝retry登记并清记录。
- 原附件记录/helper按短测试间隔过期移除，宿主通知；保留外部引用的附件显式移除后句柄也立即失效，不读取实际文件。
- 全部旧C11、6组Swift参考、隔离Store/身份/B1/B2配置、R1延迟、R2 worker/IPС空闲循环继续通过；原92文件与正式测试符号/旧UI依赖检查保持。bash语法/diff检查通过。

未创建IP socket/运行客户端/发送数据文字附件，R2旧检查仅AF_UNIX IPC，无生产密钥/存储访问。新精确CI发布后待核对，不能预填通过。

## 阶段与后续

本段补齐已开放的原发现/收信路径所需retry/trash生命周期代码，不将B2整个产品运行时标完成：真实收包下可中断I/O、原配置/联系人并发状态归属、原CryptoManager单例/私有存储隔离、生产信任与协议接点仍须B3/B4实际接线。原连接/下载任务仍待授权/取消提供器，不能直接置ready。12E2采用/替换路径回归、文件目录图片、13F最终实体测试仍待。

按用户“继续下一步，不因待审停住”的要求，Windows审本代码/测试/新精确CI；反馈本Issue与对应PR双处，写交接标识、完整SHA、范围、阻塞项或通过结论、CI和下一执行方。Mac下一工作是B3同一Store密码学/信任提供器的离线实现；R3有阻塞反馈先回修，R3未接收前不把依赖链写为全部通过或切生产。无需Windows运行客户端/发送或用户操作，也不另派一轮计划审阅。

## Windows P2耗尽清理竞态修正

Windows对原042d5a0明确暂不接收：旧tick在前置timer检查后已进入耗尽报告，而同key新消息在它最终remove前替换记录，会被旧remove误删。现将耗尽后的删除改为sendList同锁比较当前记录仍为本次retryInfo才移除；若已替换，立即返回，不清新记录/附件。invalidate仍异步，不在集合锁内等待runtime。

确定性回归使用测试宿主的retry_exhausted报告暂停已通过旧记录检查的真实tick。另一线程调用实际sendMessage插入同key新记录（timer登记等待被暂停的runtime队列）；确认替换发生后才放行旧回调，检查新记录/句柄仍在、新timer实际继续重发、原RECVMSG仍能正确ACK取消。不是只在tick开始前替换，也不是靠重复运行碰概率。`bash tools/check-ipmsg-core.sh`含本回归退出0，完整旧基线继续通过，日志build/ipmsg-core/check-r3-review-fix.log。本修正新完整SHA/CI由原Issue/PR回执固定，旧CI即使成功也不代替修正提交，R3仍待Windows复审，不标整体接收。
