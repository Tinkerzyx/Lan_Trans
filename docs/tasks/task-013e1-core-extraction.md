# LanTrans 13E1 原Mac内核无旧界面目标与离线桥接

状态：实现与本机检查完成，待Windows代码审阅/CI。前置最新13D审阅已接收0a5b15d28f49651f469330d670f8c5ec424c5ec4，无阻塞；旧f03e47a建议不适用。

交付platform/macos/ipmsg-core的源补丁、宿主接点、类命名隔离、固定宽度C接口与说明；tools/build-ipmsg-core.sh和check-ipmsg-core.sh；C11/Swift检查及Mac CI接线。详见[实现说明](../../platform/macos/ipmsg-core/README.md)和[13E1回执](../reviews/task-013e1-core-extraction.md)。原92文件不改，生产UI/引擎入口尚未替换。

当前实际通路为原MessageCenter等对象的独立静态库和离线附件事件到Swift，旧窗口/NSApp/原更新器依赖已移除。原真实网络/重试/附件流程保留在目标中，宿主未就绪会在访问旧Config/密钥/socket前失败；不声称身份和网络已接完。

交接标识Tinkerzyx/Lan_Trans::13E1::WINDOWS-REVIEW。Windows审代码和界面解耦/入口/边界/所有权/测试接线，核对不是链接原全部UI对象或把网络偷偷交旧MacSession。完整head/Issue/PR链接在交接正文。本轮Windows不构建/运行/发送，可核对CI结果；Mac已跑本地目标和C11/Swift。

接收后下一执行方Mac，13E2先接生产身份/单一配置密钥/原单例及异步会话归属，随后在LanTrans界面做发现/文字；再分文件/目录合同适配。12E2仍采用路径需回归，替换需等价映射。本步不得直接把coreNetworkReady置YES或作为可分发联网客户端，不要求用户重启/发送。
