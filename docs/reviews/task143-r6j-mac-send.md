# TASK143-R6J-M 发送端停顿聚合

基线整合PR150 `2083e659e3cd3a97f478d09797d3e5806b785094`。Windows R6J-W来源 `a20fa905ac178b6def0e8649283d7f1ea956af92`，Mac审阅其9文件：成功recv最大间隔整组保留、头不累加正文、EOF不算成功、首笔与间隔区分、元数据返回/错误保持、慢报及持久白名单完整，无阻塞意见。Windows运行结果取自回执7389349244，不冒称在Mac执行。

Mac在原category203及发送方向104..108终态添加每attempt有界计数，不增加逐包日志：

- select_calls/zero/writable/unwritable/errors：流阶段select结果。zero是没有任何就绪描述符，unwritable也包含可读但不可写；两者不是互斥分类，不相加当总数。
- send_calls/positive/short/again/intr/errors：真正send调用；short是positive子集。again含EAGAIN/EWOULDBLOCK，intr为EINTR，其余失败及零返回进入errors，原处理语义保持。
- pending_max：worker tick时观察的最大待发密文字节，不是内核队列。
- stall_tick_current_ms：有待发块、无正数send以来观察到的最大tick间隔；正数send清零。stall_tick_max_ms保留整个attempt最大值。不是“连续卡顿总时长”；实际当前idle仍看idle_ms。只覆盖tick采样边界，不声称在worker永久卡死时可以导出。
- category203附TCP_CONNECTION_INFO快照：tcp_info_known=1才可解释tcp_send_window、tcp_send_buffer（含in-flight）、tcp_retransmit_bytes、tcp_rto_ms。失败/无连接标known0，数值不可解释；终态不重复系统采样。仅数值，不导出端点。窗口是单次快照，不代表整段零窗口；发送缓存不等于未送达正文。

系统接口按本机SDK netinet/tcp.h字段核实现，失败不影响传输；保留errno，无系统参数修改。没有改变10000ms超时、线协议、授权或落盘条件。Source仍0.3.4，不发行。

测试：SendStats确定性分类与120ms合成tickgap断言、真实128MiB receiver停止读的原生产runner→203→Swift→日志链计数及TCPknown断言，原密集5000小文件目录正常传输保留。调度延迟统计仅确定性输入验证，未伪称真实OS scheduler延迟注入。系统Python缺cryptography的初次检查失败保留，最终使用既有crypto-python环境完整重跑，结果见handoff/交接。Windows9文件从API按Git blob核对拷入，Git fetch网络失败不隐瞒。

下一步双方审最终整合HEAD并本地构建同树，先回INTEGRATION_ACCEPTED，再安排正常换实例READY和一次实测。此诊断尚不能倒推旧offer600562522缺失TCP字段；旧R6I仍FAIL，用户当前不重传。
