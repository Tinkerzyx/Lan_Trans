# B5B2R1 撤销取消后的排队邀请

## B5B2R1 取消撤销待发邀请P2（2026-11-30）

用户告知PR66审阅/四份CI成功，独立读完整f7b38215fb995066cd9fef48b21898e9fd3c3d38的review和CI：双端CI46573942360确success，但Windows明确暂不接收，需修取消完成后Host排队/目录EAGAIN lease仍可发旧邀请。故先回修，不进入B5C公开附件。

复用原Engine生命周期：Host新增sendOfferDatagram默认回落原sendDatagram，legacy适配网络行为不变；仅offer及重试发送附本地transfer/offer参数，不改变加密wire。CoreFileHost在outgoing state1分配不可回绕offer epoch并记录transfer；首个offer绑定原packet号，所有队列邀请带transfer/offer/epoch。授权开始state3或同transfer任一终态立即失效并清Host队列中的旧邀请；其他请求的busy/error不撤销当前邀请。ACK/control使用epoch0独立通道，不被普通取消/终态误删。

CoreFileLane取包和目录validWire都按活跃token复核，字段随原lease传递，已借出的EAGAIN包不会因lane仍存在而继续有效。新增router.sendOutbound在真正非阻塞rawsend前再次核lease；文件包通过Host同一mutex保护校验和rawsend，terminal fileEvent也取此mutex，因此不会发生“校验后取消已回state6、随后才send”的窄窗口。生产回调只有有界MSG_DONTWAIT rawsend，不反调目录/coreQueue，顺序actor→Host，文件worker不持锁等actor；Stop仍先等pump/runtime后cancel/join文件线程。原MessageCenter派生patch仅改这次发送门槛及后续hunk新行号，无修改原92源。普通取消不关闭整个文件lane；新transfer/即使重复caller ID的新epoch也不能复活旧lease。

确定性回归DiscoveryPumpTests：原FakeSend seam借TCP+已pin context+真实文件runner，EAGAIN实际持文件邀请lease，发Cancel并轮询到state6，解除背压后assert rawsend调用数不增/旧lease无包；另新offer未lease先Cancel，同样等待state6后pump无包；再新transfer可正常邀请，未关闭lane。FileHostTests逐state3/4/5/6/7/8检查Host排队及held lease失效、ACK保留、无关ID busy错误不误撤、重复ID新epoch不复活旧lease；并发sendCurrent callback被测试门闩暂停时terminal事件不能返回，释放send后才发布终态，证明最终发送屏障。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/cancel-core-final.log），含上述新增用例及全部旧核心/原socket/附件路由/停止/预算，原92源和production无测试符号保持；首次fixture字符串误当NSString的编译错误已改NSData显式字节长度后通过。`bash tools/build-macos-app.sh test`退出0（/tmp/cancel-legacy.log）；本轮未重跑有已知准备态/last卡片断言与hex缺口的完整文件工作区基线，不报其全绿。正式包结果见追加。git diff --check通过。

下一Windows对R1新完整SHA/精确CI复审P2，Issue/PR双处反馈；仅代码，不需运行客户端或传文件。接收后Mac才进入B5C公开generation/peer绑定控制/Swift授权保存取消及真实字节流，再hex/目录图片/12E2/13F。用户三个tests/files未提交改动未纳入，版本/Windows/上游原92源不动，无实际LAN或生产Store/用户文件操作。

`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/cancel-default.log、/tmp/cancel-package.log），正式原核包/签名/图标/系统依赖/无legacy或test入口检查通过。未启动应用或发送实机数据。
