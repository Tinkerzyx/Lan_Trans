# B5C1 文件控制与实际TCP流

## B5C1 公共文件控制与原Facade TCP字节流（2026-11-30）

已独立核PR68完整dc45f7972a9f64e3e69e650daa50a5eba119152d：Windows接收P2回修/B5B2静态路由范围，精确CI46580156435双端及全部步骤success。不把旧PR66拒收重写为通过，也不当新字节流验收。进入B5C第一增量。

新增LT_ICFilesEnable与LT_ICFileCommand，全部coreQueue串行，显式native handle generation（LT_ICGetState）+完整68字节peer；运行态/代次/已启用filePeer不符NOT_READY且输出0。Enable复用已审单TCP/已配置peer与同Store key租约，失败回滚TCP不伤UDP/chat；只准备本地handler，不广播文件能力/不表示对端已协商。test archive强制loopback，正式固定已绑定UDP端口/ANY，无生产端口身份覆盖。私有test enable改用同helper，旧回归保持。

op1普通文件offer输入transfer必须0，Facade原核分配不复用低63位ID；op2保存/op3取消/op4拒绝输入非零transfer，输出保留包括incoming高位的uint64。path仅1/2使用，显式UTF8长度<=4096、无NUL；2/4绑定已发布当前incoming state2，错误transfer/终态拒绝；metadata缓存先更新再发布UI事件。目录/Engine仍复制命令异步执行，OK只是排队；文件访问/不覆盖/临时文件/授权保持原引擎，不在coreQueue做磁盘I/O。caller必须同时遵守handle生命周期和UI代次隔离，native generation不是UI generation。B5C2才接UI调用。

DiscoveryPumpTests扩展实际TCP路径：publicEnable拒旧generation；已确认peer启用；原Facade选择临时fixture，经原UDP pump出加密FILE；测试peer解析原offer/fileID、用独立peer key封装已有modern文件请求，连接原TCP监听，真实授权后读完整密文并用既有CTR工具解密，逐字节匹配18字节fixture，Facade回state4/completed18。测试使用独立身份/key但复用本项目crypto/codec，不是独立Python密码学oracle。保留原源端点/pin/重放/取消P2回归；Stop后验证TCP不再接受连接，而非TIME_WAIT期间立即可重绑端口。未测新Facade正向保存字节流、覆盖/目录/图片/hex，这些仍待。

公共API回归：旧代次/wrong peer offer输出清零、原核分配ID/缺失源异步state7空名、incoming高位ID state2，错误ID拒绝不影响当前offer，正确公开Reject保持64位ID并回state8。文件lane以发布状态缓存拒绝过期transfer/非pending保存或拒绝，普通取消不关闭lane。真实TCP完成测试首次fixture名含17但实际18，错误固定长度断言已改按actual fixture.size校验后最终全核心通过，非产品流失败。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5c1-core-final.log），包含新实际TCP stream/公共绑定校验/所有旧回归和原92源/production测试隔离。正式包检查增加FilesEnable/FileCommand符号断言，结果见追加。未改legacy引擎/worker，本轮未重跑存在已知准备态/last-card/hex边界的完整legacy文件工作区；用户三个tests/files改动未纳入。git diff --check通过。无用户应用/生产身份Store/当前LAN或用户文件操作，只有test archive/loopback/临时fixture。

当前不是完整B5C：Swift仍不调用FilesEnable/Command，不消费file_event为卡片，不声明文件能力，附件按钮关闭。下一B5C2接远端能力/本机listener状态协商、不可变代次peer/transfer绑定的Swift保存授权与取消、入站真实字节流/hex及TCP重连/TIME_WAIT恢复验证，之后目录图片/12E2/13F。Windows本轮只审公共C合同/生命周期/实际测试证据和同SHA CI，Issue/PR双处回执，不需实机操作。

`bash tools/build-macos-app.sh production`与`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5c1-default.log、/tmp/b5c1-package.log），正式默认包FilesEnable/FileCommand符号及无legacy/test入口检查通过。只构建，不启动用户应用。
