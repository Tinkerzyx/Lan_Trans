# B5C2B1R2 CI预算

## B5C2B1R2 云端执行预算收口（2026-12-01）

Windows已核R1完整4fe4e9409eabb2b658c04a7e724c22b88686476f的方向P2及真实JSON→Swift/model回归修复正确、无新增源码阻塞，但Issue75/PR76整体暂不接收，需精确最终SHA双端完整CI。直接读取check-run142505607579 annotations确认“The job has exceeded the maximum execution time of 10m0s”；此前“取消原因未确证”现已查明为执行超时，arm64容量排队notice不能替代此原因。原样重跑的attempt2在本轮开始时仍进行中，不把重跑请求当收口。

本增量只将ci.yml macOS job timeout-minutes从10调整20，Windows25不变，步骤/覆盖/源码/测试/依赖均不变。当前完整基线包含多次原核构建及R1新增第二次完整core运行，以保证每次新鲜真实metadata；选用足够有界预算保留这些检查，避免为了提速依赖旧产物或删覆盖。20分钟为上限，不是期望耗时；后续可独立优化重复构建，但不在本CI收口夹带测试链改写。

本地只核配置差异及git diff --check，不重跑未变产品代码；R1本地全核心/真实JSON边界/原核聊天/正式包成功证据保持。实际结果由新完整SHA的云端双端CI判定，运行中/取消/单平台成功均不称全通过。用户三个tests/files改动不纳入，原92源/Windows/版本0.3.4不变。既有本地hex综合early EOF失败边界仍保留。

下一Windows审本预算差异、新精确SHA及完整双端CI，在本Issue与对应PR双处回执；须结合PR76已核源码范围，不把父PR的10分钟取消当成功。仅代码/CI，无需启动客户端或发文件。接收后Mac继续B5C2B2动作/保存取消/能力/listener就绪；附件按钮仍关闭，hex/目录图片/12E2/13F与B4F补证待后续。不合并、关闭或发行。
