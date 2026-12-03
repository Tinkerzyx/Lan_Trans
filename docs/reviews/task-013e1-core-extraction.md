# LanTrans 13E1 实现回执

2026-11-30，Mac执行完成，待Windows代码审阅与CI。基线0a5b15d28f49651f469330d670f8c5ec424c5ec4。最初读取审阅时只有旧f03e47a，明确未将其当新路线接收；按用户已确定方向开展不替换生产的离线目标。随后读取到Windows对0a5b15d的正式接收，无阻塞，采用新路线。

## 实际代码交付

构建从原92文件hash清单验证源，复制原src并应用5文件零上下文最小补丁；编译18个原ObjC源和桥接成arm64 libLanTransIPCore.a。真实MessageCenter网络/发现/应答/重试/消息/文件目录代码保留，不是另写替代网络流程。原窗口控制器、AppControl、NSApp和Sparkle从目标断开；Cocoa数据类型保留。核心宿主事件、hostname/address接点以及未就绪前置门槛已落代码。

C接口支持创建、调用实际startupServer的前置拒绝、原附件解析、复制事件、代次匹配消费、停止、销毁。Stop清空旧事件并递增generation，拒新工作、幂等；不伪称当前有真实网络线程待取消。本目标没有开放身份/信任/完整聊天，也未接生产SwiftUI入口，公开消息事件类型仅保留。

原Config/CryptoManager和单例仍有未来提供器工作；入口在这些启动副作用之前拒绝，本步不创建旧密钥/配置，不发包，不改变正在运行客户端。后续不能简单置ready就投入生产。接口所有权、串行线程约束和原函数/改动对应表见platform/macos/ipmsg-core/README.md。

## 实际命令与结果

bash tools/build-ipmsg-core.sh：最终退出0，静态库arm64；nm检查无原窗口/NSApp/更新器符号。首次链接检查发现遗漏NoticeControl，补事件接点后通过；原NSDrawer/SecAsn1等弃用警告保留。初次补丁生成器在临时目录转换失败后修正，没有修改原92文件。

bash tools/check-ipmsg-core.sh：最终退出0，C11及Swift均通过；包括固定ABI32字节/字段偏移、容量失败保留事件、6个真实Windows参考附件到Swift、中文/emoji和64位字段、输入失败不发布部分事件、队列128上限、Stop代次和旧代次拒绝、重复Stop/独立句柄。每次修改后重跑有针对性的检查，最终log在build/ipmsg-core/check.log，构建日志build.log。没有声称运行完整消息加解密或跨机协议。

bash -n两脚本、增量git diff --check、原92文件集合/大小/hash验证通过。Mac CI增加同一离线入口，原Windows/Mac检查保留；远端结果须后续实际核对，不预填成功。没有运行Windows工具，不改版本、图标、正式界面、原上游或三个已有测试修改。构建不是功能发布，VERSION.txt保持0.3.4。

## 下一步

交Windows审完整代码增量及CI实际结果，重点看：源补丁的真实UI剥离、未就绪门槛在Config/Crypto之前、C/Swift所有权和代次、公开离线范围与未接生产限制。反馈Issue及对应PR，完整head由发布正文提供。

接收后Mac13E2先接LanTrans真实生产身份/单一ChatStore/配置提供器和原单例/线程归属，再把原内核发现/文字接到LanTrans界面；网络失败、重试和通知进一步映射为产品事件/命令。文件/目录后续分任务接现有保护合同；12E2不自动关闭。本步没有用户现场操作任务。

## 精确实现提交的远端CI核对

实现f455f96c9e98a650f2912429cc84dd6c1b99c9ab已发布PR#17 / Issue#16。通过gh run view独立核对[CI 46401087364](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46401087364)的headSha正好等于该实现，completed/success；Windows和macOS两job全部步骤success，新增Build extracted upstream Mac core and verify offline C11 Swift events步骤success。基于元数据核对，没有下载逐行日志或冒称Windows重新运行Mac测试。本文后续证据更新不改变实现/受测代码，普通app产物仍是原生产入口。
