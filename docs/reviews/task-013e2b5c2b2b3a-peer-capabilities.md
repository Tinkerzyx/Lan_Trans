# B5C2B2B3A 原核能力观察

## B5C2B2B3A 原核能力观察与字段绑定（2026-12-01）

已核Issue83/PR84正式接收89a7053c8a54ca0414dbb018c413f13c930308d6，精确CI46630361550双端全steps success。依Windows完整合同开始B3，先实现原核能力观察A，再B处理真实listener/Enable/撤销及UI；本增量不把字段观察当授权/本机就绪。

复用ChatStore原公钥回答解析，增加可选capabilities重载，保留原两参C++方法与原校验/导入行为；新CoreProviders解码函数仅在完整回答/DER有效后输出原始uint32套件，失败cap清0。CorePeerDirectory收到真实v1 key answer后，在原offerPeer pin/端点检查成功的确切记录保留crypto mask。host options仍来自独立Discovery，绝不从其推导crypto。记录已有peer/key/address/port/ticket，另加不回绕cap_revision，crypto/有效presence变化、EXIT等推进；畸形回答/变端点/不符key清crypto，错误来源回答不覆盖。

新增只读公共LT_ICGetPeerFileCapabilities：显式generation+peer68字节，48字节固定宽度快照，含原options/crypto、native generation/ticket/revision/端点及分层flags：confirmed pin/lane1、同端点online2、host附件+加密附件+IPDict组合4、现代RSA/AES256/SHA256/IPDICT_CTR8、legacy RSA/AES256/SHA256/PACKETNO_IV16。它不打开TCP、不Enable、不广播、不发UI ready，不改变原FilesEnable/Command合同；所有flags齐也不能当本机已就绪或文件授权。旧generation/未知peer失败清整个输出，C11静态验证48字节及revision偏移32，正常包验证新符号。

真实报文回归扩展DiscoveryPumpTests：Windows既有参考65920006原样保留、confirmed前不置pin flag；同确认ticket/端点分开测试synthetic41d00004与完整host flags、错误来源回答无修改、40500004缺PACKETNO_IV、畸形回答撤crypto但保chat、host附件能力丢失、EXIT/重新ENTRY、端点替换清绑定，revision变化及旧generation全输出0。使用真实原收包/目录/Facade查询，不是只手写JSON。原全核心、独立Python在线文件/聊天与绑定回归保持。

### Windows下一项能力向量配合（B3A-W1）

仓库tests/protocol/crypto-capability-reference.txt及crypto-reference.md记录真实Windows GetCapa导出65920006；该值与现代40500004掩码交集是40100004（缺IPDICT_CTR），与legacy40900004交集完整。不能把synthetic41d00004当实际Windows回答。请Windows用已有合成keys/导出工具，核当前EngineService/消息路径在IPDict配置下实际发送的公钥回答/EC，以及现代IPDict与legacy0x60/0x62文件请求的套件位与编码，提供对应可核查fixture/命令/源码位置，说明是否在GetCapa后另OR IPDICT_CTR、配置/路径差异。不启动生产客户端、不读生产Store、不发LAN或用户文件；无需用户配合。若需新增fixture，独立Windows提交/PR关联本任务和精确SHA，反馈位置本Issue及对应PR，不混其他repo。

本轮只做观察和能力失效标记，尚未以revision门控/撤销活动file context、关闭或恢复TCP，也未自动调用FilesEnable、发布kind13或启用按钮。端口冲突保文字/撤销直接旧动作/恢复快照、图片独立禁用等仍为B3B要求；不得以旧原listener占用用例冒充本能力就绪集成已测。现有hex缺口、legacy准备态/last-card/early EOF及B4F补证保留，目录图片/12E2/13F待后续。

原92源/Windows/版本0.3.4不变，用户三项tests/files不纳入；只有测试身份/loopback/临时fixture，没有用户应用/生产Store/当前LAN操作。不合并关闭发行。下一Windows审新API/字段来源绑定/负向回归/精确CI并提供B3A-W1向量，在本Issue及对应PR双处回执；接收后Mac做B3B真正就绪与撤销接线。实际命令结果见追加。

最终命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b3a-integration.log，含全check-ipmsg-core及能力报文/在线文件/源绑定/独立聊天）；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh` 退出0（/tmp/b5c2b2b3a-chat.log，旧两参codec/Store/聊天路径）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b3a-default.log、package.log）；`git diff --check`通过。最后仅补confirmed前flag负向断言及整理头文件注释，按check-ipmsg-core.sh同clang++参数重新链接运行DiscoveryPumpTests退出0（/tmp/b5c2b2b3a-capabilities-final.log），未并行读写原核归档。未重跑已知hex失败的完整legacy文件工作区，不将旧聊天通过扩大为文件全绿。
