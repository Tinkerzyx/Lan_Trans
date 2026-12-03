# TASK143-R6 回发中断定位

同次 offer316930664/request1796321588：Mac 在连续 10000ms 无成功 socket I/O 后报 error5 并关闭；Windows 接收侧记录 PeerClosed（recv==0），随后转失败。不是固定总时长 466 秒截止。Windows 多记 2590 字节，恰等最后文件首 recv；与 Mac 仅整块发送完才累加 outputPayload 的实现相符，但旧日志没有 outputAt，不能视为唯一原因的证明。

Windows 回执：Issue143#7383845431。其保留段仅末尾约 1.921 秒，累计 dropped74964；不能用末段无 DiskFailure/Timeout 证明整个传输无写盘停顿。两端时钟未同步，不按 wall time 推断细粒度先后。

## 本地诊断改动

新增 category203，在超时清理前记录数字快照，不改网络协议、授权、超时阈值或成功判定：

- idle_ms：距离最后成功 socket I/O 的毫秒数。
- tick_gap_ms：两次文件 worker tick 的间隔，辅助识别 worker 本身阻塞。
- pending_bytes/output_offset/output_payload：本块剩余密文字节、已发偏移、整块正文记账量。包含目录头时不能直接将 offset 等同于正文进度。
- producer_status/producer_ms：最近一次目录 producer next 返回值及耗时；0取到数据、4暂时无数据、8结束。它不能单独定位后台 producer 的具体文件系统调用。
- socket_writable：当前非阻塞 select 结果，0不可写、1可写、2无连接或观察失败。
- io_flags：位1有TCP、2正在连接、4流阶段、8接收方向。它们是位掩码值，不是位序号。

快照通过 native bridge、Swift 解码及数字白名单落入现有滚动日志；旧日志仍能读取，不记录文件名、路径或内容。成功路径不增加快照；两份滚动日志和队列容量不变。当前本地改动不是已经修复现场超时的声明。

## 定向验证与下一步

新增隔离 loopback 回归：128MiB 合成目录，接收 peer 主动暂停读取，直到 Mac 报超时（测试上限30秒），要求失败前产生 pending>0、socket不可写的快照，并实际经过 native→Swift→日志导出；另外核新字段在磁盘日志重新打开后仍可导出。原正常目录、取消、恢复、图片等回归通过。首版32MiB固定暂停12秒没有稳定触发超时，不能作为负例；改用终态信号同步等待，避免暂停长度及系统缓冲差异造成测试误判。

最终合成快照：idle_ms11384、tick_gap_ms2、pending_bytes9684、output_offset23084、output_payload32768、producer_status0/producer_ms0、socket_writable0、io_flags5、native/facade dropped0。证明该次隔离场景是有数据但连接不可写，并非 producer 空等；不将它冒充用户现场证据。

Windows 下一项先做本地定向诊断：给 RecvDirFile/RecvFile 的 recv、OpenRecvFile、WriteFile、CloseRecvFile 的 FlushFileBuffers/CloseHandle 增加慢调用数字耗时与累计字节关联。尤其核每个文件同步刷新是否造成停读；保留原落盘保证，不直接移除 FlushFileBuffers。没有新实机证据前不宣布 Windows 是根因。

本轮不要求用户重传、不重启旧失败实例、不运行云端CI。双方本地诊断完成后集中到同一整合分支，本地验证再决定一次受控实测；最终通过才按用户流程融合并跑一次CI。
