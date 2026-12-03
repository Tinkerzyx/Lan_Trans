# LanTrans 13B 原版独立构建

状态：Mac构建和用户辅助基础启动观察已完成，Windows已静态接收c98e78b；详见[13B回执](../reviews/task-013b-independent-build.md)。父任务13；前置13A源码已在PR #3，未以本任务代替其审阅。

先运行xcodebuild -version及-checkFirstLaunchStatus，确认完整Xcode。使用原始快照和隔离build/task13b/packages、DerivedData目录解析依赖，记录Sparkle解析版本、校验信息和许可。不得修改上游快照以跳过依赖。

依赖取得后，优先Debug、arm64、CODE_SIGNING_ALLOWED=NO进行本地构建；产物是原版实验应用，不是LanTrans发布版。构建成功后检查架构、嵌入依赖、版本和运行资源。首次启动前核对现有网络监听，避免与LanTrans争用2425端口，分开存储身份/设置；启动观察需如实记录。核对Acknowledgement.pdf逐项声明及依赖许可，最后交docs/reviews/task-013b-independent-build.md。

工具链、依赖下载处理、12.0实验构建参数和最终结果见回执。下一步审阅本项，随后13C离线兼容对照；不重复安装Xcode。
