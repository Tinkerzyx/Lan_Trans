# B4A 原界面接入候选

## 13E2B4A 原LanTrans UI接入候选（2026-11-30）

以C3完整879d7ca939f5921fbf010a4e8b1094d3b5defcd2为base，B4尚未整体完成。新增OriginalCoreTransport实现现有SessionClient，编译开关LANTRANS_ORIGINAL_CORE选择原核，原UI布局/品牌/图标/版本保持；既有默认产品构建暂不切换。候选脚本构建原库，完全不链接MacSession引擎，应用原进程单串行拥有句柄/定时drain，显式connect验证IPv4后Prepare/Start；关闭Free走原Stop/EXIT。订阅仅选择输入IPv4对应offer，票据/精确指纹经现有弹窗明确确认，拒绝则关闭；只把已确认所选peer的认证正文交现有消息界面。回调投主队列，UI代次与native事件代次分离，旧回调由现模型隔离。

B4A是接入骨架/候选，不是完整B4：新公开发送接口尚缺包号/请求关联，无法正确套现有“待发/送达/超时”卡片，因此新增SessionClient.supportsTextSend默认true、候选false，候选禁用发送并明确状态；默认旧实现和mock行为保持。文件功能不声明支持。下一B4B先补原核包号/peer关联SEND/DELIVERED/FAILED事件并测试，再接发送与联系人列表/在线呈现；之后才能切默认构建、派有界Windows GUI互通。C3快照此增量尚未显示完整联系人列表，不能称已完成。

实际验证：bash tools/build-macos-original-core-app.sh退出0（/tmp/lantrans-b4-build.log），生成build/macos-original-core-app/LanTrans.app，仅构建/ad-hoc签名，没有启动或调用生产Prepare/广播。原macOS源码/许可证一并打包。独立Swift UIAdapterSmoke编译运行退出0，验证初始化无网络/非法IPv4在Prepare前拒绝/发送门槛。新增tools/check-original-core-ui.sh并接CI。LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh：模型、现有Swift/C文字双向/重试/重连、C11检查PASS；随后FilePeerTests.py文件传输early EOF退出1，尚未定位，未宣称全通过，用户三个既有tests/files改动保留且未纳入。首次默认python缺cryptography后改用已有虚拟环境，无安装依赖或覆盖配置。git diff --check通过。Windows/原92源/版本不动，无发行。

下一Mac：B4B完成发送事件关联、presence联系人列表、候选回环集成/旧文件失败定位后再切换默认；Windows当前只代码审阅，Issue/PR双处携带完整SHA/base/范围/结果/CI反馈，不运行客户端。总任务文件目录图片/12E2/13F仍待，用户无需操作。
