# LanTrans 13E2B1 回调准入实现回执

状态：代码及本机检查完成，待Windows代码审阅/CI。基线任务卡626736b1665d1d4d1f69d5d3fd39f898f22a9b93，13E2A修正c8bd3d6612f8b3299ec9453e8007986f64f0129c已源码接收且精确CI46421603697双端success，唯一前置条件已满足。此次不再重审A。

真实改动：MessageCenter的host改为创建时固定generation的LTIPSubscription，弱持原owner，所有原报告/消息宿主接点沿该订阅传递固定代次；不读取到达时owner.generation。receiveCode在复制和dispatch前锁定预留pending，128条/单条64KiB/合计1MiB；单独已入队事件仍128条/4MiB。溢出原子关准入、最多一个额外终止block，Stop/Free关闭准入，获准回调finally返预算，复制异常也返还且不递归投递。没有更换网络引擎或启动socket。

实际执行bash tools/check-ipmsg-core.sh退出0：旧C11/Swift6组参考与提供器完整回归通过；新确定性测试暂停真实串行队列并各灌256条，数量预算恰128，60000字节负载预算恰17、字节<=1MiB；恢复后pending条数/字节均0、明确overflow终止。Stop后灌256条预留0。真实订阅延迟回调在Stop/Free后完成计数，再查新owner无旧事件。测试暂停/统计接口仅test库，生产nm仍无测试符号。

log为build/ipmsg-core/check-b1.log，原源集合/hash由构建入口检查，增量diff与脚本语法通过。未用真实身份/用户Store，没有联网、运行客户端或发送。原92文件/版本/正式界面与三份既有测试修改未变。CI结果需对新精确SHA核对，不用A的旧成功替代。

边界：本步只保证当前宿主回调和待投递工作有界；未来原socket/timer的每个订阅必须实际绑定该票据，目前真实线程/Config/UserManager/密码学尚未接通，Start仍NOT_READY。按合同停止后句柄不重启，不宣称已实现运行中网络取消。参数字符串由内部原生代码提供，UTF8预算是负载限制，不是完整进程内存配额。

交Windows只静态审真实订阅/准入/预算归还/异常/测试和精确CI，反馈Issue及PR带完整SHA；不要求构建Mac库/启动/发送。接收后Mac继续13E2B2原配置与单例线程归属，然后B3密码学/B4界面发现文字。用户当前无需操作。
