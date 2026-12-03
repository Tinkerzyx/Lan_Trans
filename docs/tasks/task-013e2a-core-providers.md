# LanTrans 13E2A 生产身份存储提供器与串行事件

状态：有界代码实施及本机检查完成，待Windows审阅/CI。前置13E1已接收b9f55b61247888e57cc2df985873800484869c67，仍遵循原Mac内核基础加LanTrans界面。

交付CoreProviders生产适配、原MessageCenter身份绑定、单准备owner、内部串行队列、V2完整事件、停止/旧代次异步回调隔离和测试隔离。详见[实现说明](../../platform/macos/ipmsg-core/README.md)及[本轮回执](../reviews/task-013e2a-core-providers.md)。

本轮完成身份/Store宿主接点及桥接线程归属，不开放原网络：原Config/UserManager/CryptoManager/端点/定时器仍待13E2B统一提供器与会话归属。Prepare不代表传输或认证ready，Start仍拒绝。不能宣称正式LanTrans已换核，不能简单置ready开启旧存储或两套引擎。

交接标识Tinkerzyx/Lan_Trans::13E2A::WINDOWS-REVIEW。Windows审实际代码及CI：生产/test边界、单owner/租约失败回滚、既有Store路径/公钥复用、原身份绑定、32/64字节ABI和事件容量/代次序号、回调队列和异常边界。指令完整head、实现/CI SHA、Issue/PR链接在交接正文列明。

Windows不需要构建Mac库、读取实际存储/密钥、运行客户端/探测或发送。接收后Mac执行13E2B原Config/UserManager/密码学与原线程会话适配，完成后才能分步接LanTrans界面发现/文字。当前用户不操作客户端，不重跑原版实机。
