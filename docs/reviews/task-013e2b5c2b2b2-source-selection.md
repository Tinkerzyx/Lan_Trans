# B5C2B2B2 源选择与就绪合同

## B5C2B2B2 源选择快照与能力启用合同（2026-12-01）

已核Issue81/PR82正式接收0a8ff178467808d308276e6e7be06ecb60c7c52f，精确CI46622744689双端/全部步骤success。继续源选择授权；能力启用涉及既有wire字段，先写明输入合同并交审，生产启用留B5C2B2B3，不将公告options直接当授权或虚报整个能力阶段完成。

新增FileSourceBinding(UI generation/native generation/peer)，与具体transfer的FileBinding分开。SessionClient有显式bound offerFile入口，默认拒绝；原核client声明requiresBoundFileSource，generation-only offer不能降级。ChatModel只在当前明确文件就绪快照下捕获source，在选择返回时复核完整source/当前peer/代次/可发状态；NSOpenPanel闭包保留打开时快照。native adapter的io上再复核ready/handle、当前已Enable文件context代次、原核运行态代次和peer，最后公开LT_ICFileCommand Offer分配ID，错误清输出。Stop清context代次。legacy保持nativeGeneration0的本地快照/旧接口，旧ModelTests单独重编运行验证。

本地kind13只是Swift内部就绪事件合同，携完整source才可使bound client的模型fileSupported=true；普通文字kind4(exitCode1)不再能启用原核附件，身份/peer变更、断开/结束清source。正式adapter本轮没有发送kind13，仍不调用FilesEnable，不广播文件能力或开启附件按钮。测试显式合成就绪通知绑定真实test-only Enable结果，不能称远端能力协商已通过。

测试：假client验证同UI代次但native context换代后旧选择拒绝、完整source与目标路径传递、ID-only offer不降级；真实已Enable测试context，经生产offerFile→公开C API分配ID→live adapter卡片→Cancel，错误UI/native/peer源绑定输出0拒绝；重连后旧source直接到adapter也拒绝。前轮独立Python在线Save/Reject/防覆盖/重连与全核心/信任/聊天回归保持。最终命令结果见追加。

### 待审的能力启用合同（下一B5C2B2B3）

- 现状：CorePeerDirectory公告固定0x03c00000，密钥请求/回答为0x40500004；CoreProvidersDecodeAnswer只输出DER、丢弃capabilities。共享Discovery声明options informational，不能凭联系人行给出“文件已协商”。原Windows ipmsg.h既有FILEATTACHOPT=0x00200000、CAPFILEENCOPT=0x00040000、CAPIPDICTOPT=0x02000000，属于不同字段/能力，不能混同公钥回答的加密套件位。
- 下一步在原核目录保留与确切peer/端点/key ticket绑定的远端能力，按已有协议做能力判断，不在Swift重新解析原始wire。未知/不匹配/能力不足不启用；本机只有LT_ICFilesEnable真正成功、同native代次/peer持有listener/context才发kind13。打开TCP失败保留文字会话，发明确不可用状态，不声称可收文件。
- 本地公开能力/对端回答只能反映已就绪且受支持的真实功能；file lane停止、peer/端点替换、Stop/旧代次必须撤销源快照并禁用动作。仅普通文件，图片/目录不随普通文件开关自动宣称完成。现有hex request缺口需在正式双端文件验收前解决并单列测试；保留输入预算/签名/同Store pin，不绕过原授权。
- Windows本轮除审源选择代码/精确CI，请核以上既有位与Windows真实能力路径，反馈所需能力组合/拒绝降级和listener失败边界；只静态审阅，无需客户端或用户文件。下一Mac依回执实现native readiness/生产接线，不把此设计稿当已实现。

无用户客户端/生产Store/当前LAN/用户文件操作，原92源/Windows/版本0.3.4不变，用户三项tests/files不纳入。既有legacy hex early EOF/准备态/last-card与B4F补证仍保留，不称完整工作区全绿。不合并关闭发行；下一Windows在本Issue/PR双处回执后Mac做B5C2B2B3，再hex/目录图片/12E2/13F。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b2-integration.log，含全核心/真实Offer/Save/拒绝/取消/重连/源快照与原独立聊天）；`bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b2-default.log、window.log、package.log）；`git diff --check`通过。legacy ModelTests使用既有build/macos-app-test/libLanTransSession.a，以check-macos-app.sh相同swiftc参数重编并运行退出0（/tmp/b5c2b2b2-legacy-model.log）；未重建或宣称完整legacy文件工作区通过。窗口为无transport离线渲染，未实机点击源选择。
