# 13E2B2-R1 原发现延迟任务归属

交接标识：`Tinkerzyx/Lan_Trans::13E2B2-R1::WINDOWS-REVIEW`。对象Windows代码审阅端，状态待审。基线为已静态通过且精确CI成功的配置子段 `530ac94762168ed7a10d5f4700a28de4ec12690c`，PR #25 / Issue #24；CI [46428660565](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46428660565) attempt 2 Windows/Mac均success。首次Mac无runner未执行，重试成功不是修复源码失败。新完整审阅SHA与新PR/Issue由发布正文固定。

## 本次代码及停止顺序

派生原MessageCenter的两处 `dispatch_after`（上线5秒补发、BR_ENTRY随机延迟ANSENTRY）改用实例 `lt_scheduleAfter:work:`。继续运行原发送/编码块、原延迟值与原目的地址，不重写发现协议或引入另一个通信引擎。原92文件保持不变，只修改build派生补丁。

新增内部LTIPRuntime使用系统dispatch timer source与每实例串行工作队列。创建时绑定原不可变Subscription及generation，不查当前owner。登记前以条件锁预留，待执行与执行中合计64任务；延迟0至60秒，拒绝任务不入队。注册数用于处理登记与Stop竞争：Stop先关闭准入，等待已预留登记完成，再串行取消/清理。每任务完成、异常或取消归还预算并清空work引用；任务异常报告创建时宿主。原延迟被拒绝时通过固定宿主报告runtime_work_rejected，不静默改用全局队列。

Facade.close先关闭B1事件准入/标记关闭，再runtime.stopAndWait：取消待执行source、释放捕获对象，并等待执行中原块结束。此后才断engine host/runtime、用户通知、用户表、Config和Store。回调只异步进入既有coreQueue，不同步等待它；工作块不得反向调用同步C门面/Stop。Runtime直接拒绝从自身工作队列调用stopAndWait，防止把仍在用上下文的任务误称已停止。当前生产Start仍返回NOT_READY，未开放网络。

64是延迟任务数上限，不是泛化的payload字节预算；本次原闭包捕获engine/固定地址等小上下文，未开放接受任意网络大payload的公共调度API。B1宿主事件128条/1MiB pending、128条/4MiB completed仍独立有效。

## 实际验证

`bash tools/check-ipmsg-core.sh` 退出0：保留C11、6组Windows附件参考、生产/测试符号隔离、Store/身份与B1并发预算、B2配置隔离回归；新增RuntimeTests.m链接真实正式archive，另一个离线MessageCenter子类只截获发送方法，调用原broadcastEntry验证确实登记延迟补发（无socket/字节发送）。还验证：64/65准入、停止清零/幂等、实际定时执行、执行中任务阻塞时Stop不能提前返回、异常后继续运行及归还预算、取消立即释放捕获对象、20轮32并发登记与停止。未调用生产Prepare、未读取用户身份/Store、未运行客户端/探测/发送。新精确CI发布后待查，不以本机结果代替。

本机首次新增模块因signed/unsigned比较触发-Werror，已修正；原Security弃用警告保持。未升版，无产品发布。

## B2剩余路径

| 原入口 | 当前状态 | 后续动作 |
| --- | --- | --- |
| 延迟上线补发、延迟ANSENTRY | 本次接实例timer与停止屏障 | 审代码与精确CI |
| UDP/TCP server performSelectorInBackground | 尚未接任务注册/取消等待 | Mac下一子段处理监听线程及启动/停止竞争 |
| tcpConnectionThread、downloadThread、processReceivedMessage后台任务 | 尚未全部归属 | 同时处理连接socket/下载取消、捕获票据及完成隔离 |
| RetryInfo.retryTimer NSTimer及附件trashTimer | 尚未迁移 | 接原重试/过期语义与可取消生命周期，验证回执/停止 |
| CryptoManager sharedManager及旧密码学存储 | 未启用，B3待接 | 接同一ChatStore/现密码学与信任 |
| LanTrans UI生产入口 | 尚未切换，B4待做 | 全部前置满足后启用单一新内核 |

本次不是B2、13E2或实体互通完成。取消证明仅覆盖已接的延迟发现任务；离线截获不证明实际广播或ANSENTRY已跨机通过。另一处ANSENTRY调用点经源补丁核对，尚未注入原网络收包验证；B4补实接回环及双机证据。

## 接收后的执行与反馈

Windows只审本实现增量、测试/停止顺序及精确CI，不构建Mac客户端、不启动/发送测试。反馈必须同时放本Issue和对应PR：交接标识、完整SHA、范围、已测/未测、阻塞项和下一执行方。若通过，交Mac继续上表B2原后台任务/监听线程和剩余定时器；然后B3密码学/B4统一LanTrans界面。用户当前无需操作。12E2采用/替换路径回归、文件目录/图片及13F实体最终验收均未关闭。
