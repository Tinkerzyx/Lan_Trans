# 13E2B2-R2 原监听与收信后台任务归属

交接标识：`Tinkerzyx/Lan_Trans::13E2B2-R2::WINDOWS-REVIEW`。执行方Mac已实现本子范围，对象Windows代码审阅端，状态待代码审阅及新精确CI。基线 `3e26998a2e8e52e32665ba5d0656a596797bb770` 的R1已由Windows正式接收，CI [46435403183](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46435403183) 同SHA双端success。新完整SHA/Issue/PR以发布正文为准。

## 实现范围

LTIPRuntime增加每实例并发worker队列，条件锁下先预留再提交，queued+running合计16任务。和R1延迟任务64上限分开。worker持有创建时runtime，runtime固定宿主Subscription/generation；不在完成时重取当前owner。Stop关共同准入，取消/等待R1延迟任务，再等worker数归零；worker结束/异常/停止前未进入而跳过，均先释放work引用再归还数量并唤醒等待。工作队列和延迟队列都拒绝从自身调用Stop，工作不得同步反调C门面/coreQueue。

派生MessageCenter将原UDP/TCP监听和processReceivedMessage后台调用改为实例lt_startWorker白名单，继续执行原方法主体；不另造网络接收器或调用旧MacSession。两原select循环轮询runtime.isStopping，原1秒超时保持；停止不并发关闭正在select/recv使用的fd，而在登记任务全部结束后关闭并置-1。原线程锁在finally释放。避免原shutdown按tryLock误判“已提交但未入锁”任务已经停止的空档。

startupServer保留最前面的宿主ready门槛；门槛未满足仅NOT_READY，不把可离线解析的会话关闭。真正进入启动后仅允许一次尝试，原启动失败或异常会经shutdown清理已登记任务与描述符，不能重复Start关闭/reopen仍由旧任务使用的fd。当前正式宿主仍返回NO，原CryptoManager启动路径未开放；单次Start失败后的新网络尝试需新会话。

Facade.close关闭B1回调准入/代次后，实际调用engine.shutdownServer，等延迟任务和worker结束、监听fd关闭，再断host/runtime、Config/UserManager/Store。原回调只异步投递既有coreQueue，不反向同步等待它。

## 附件边界与剩余工作

本子段只交付监听/收信任务。原tcpConnectionThread/downloadThread没有正确的已授权socket生命周期和取消提供器，故实例worker白名单明确拒绝；接受连接若派发被拒会立即close(newSock)，下载入口返回nil并报告，不回落旧后台入口。原自动剪贴板下载在收信流程中明确报告clipboard_download_not_ready，保留RecvMessage及附件元数据交宿主，不暗中启动旧明文下载；文件/剪贴板能力位不宣告。原92源仍未改，只在build派生目标修改。

这不是已实现文件/图片功能或完成所有后台任务；连接/下载真正接线、可中断connect/流与授权，仍需附件阶段。原retry/trash NSTimer及回执取消还有B2下一子段，旧CryptoManager/生产网络协议与信任还有B3，统一LanTrans原界面还有B4。Start继续NOT_READY，不能按本子段打开ready，也不关闭12E2采用/替换回归或13F实体任务。当前尚不保证真实报文处理的配置/用户表跨线程并发访问合同，需B3/B4接线时核对；本段不声称生产联网ready。

## 实际验证

`bash tools/check-ipmsg-core.sh`退出0。新增WorkerTests链接正式archive，不添加生产测试身份入口：

- 16/17 queued+running上限、Stop关准入，真实执行中的16任务全部结束前不能返回。
- 两组AF_UNIX socketpair上实际运行原udpServerThread/tcpServerThread的空闲select循环，观察原锁已取得，再实际shutdown；两worker归零，engine fd均-1，原fd查询EBADF。无IP socket/bind/listen、无收发数据、无局域网探测。
- 测试专用子类只覆盖lt_startupServer，模拟登记一个原UDP任务后失败，实际外层启动清理回收尚未进入或已进入的worker及fd；重复Start不再次进入启动主体。子类不进入原密码学/身份/绑定逻辑，ready覆盖只在测试源中，未加入生产覆盖入口。
- 原processReceivedMessage方法实际经实例worker交宿主，连接/下载worker入口拒绝；40轮24并发登记/Stop后worker归零；worker自身Stop抛明确异常、报告并归还预算。
- 原C11/6组Swift参考、Store身份/单owner、B1回调预算、B2配置隔离及R1延迟任务全部继续通过。构建入口逐文件验证原92源；生产nm测试符号/旧窗口依赖检查保持。

只使用隔离Store与上述本地IPC；未调用生产Prepare/读用户身份密钥或真实Store、未启动客户端/绑定局域网/发送文字文件。原select空闲循环不等于真实UDP/TCP、认证文字或实体互通通过。Windows/Mac新CI发布后独立核对，不能预填成功。版本及Windows实现不变，三个既有tests/files修改未纳入。

## 交接

Windows审本增量实现、停止等待/启动失败、任务数量预算、白名单拒绝/能力声明以及测试和新精确CI，不构建Mac客户端或安排现场发送。反馈须在本Issue及对应PR两处，列交接标识、完整SHA、范围、结论/阻塞项、精确CI与下一执行方。接收后由Mac继续B2剩余retry/trash定时器，再B3密码学/B4统一界面，附件连接/下载在其实际授权阶段接入。无需重复审计划；当前用户无操作任务。
