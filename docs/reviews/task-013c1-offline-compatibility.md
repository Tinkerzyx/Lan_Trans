# LanTrans 13C1 离线兼容对照回执

2026-11-30，Mac执行完成，待Windows静态接收。基线c98e78b；Windows已在PR#5接收13B，无阻塞项。本轮不改产品源码或上游快照，VERSION.txt仍0.3.4。

## 实际运行

运行bash tools/check-ipmessenger-offline.sh，退出0。脚本使用Xcode27.2及13B固定Sparkle2.10.1，刷新原始源码构建后，链接原版全部对象（排除main.o）和测试main，直接调用NSData/NSString类别及MessageCenter::parseReceivedAttachments。没有复制重写解析算法，不创建NSApplication或调用网络/文件传输入口。

已有tests/protocol/v1-packets.txt、ipdict-reference.txt、crypto-capability-reference.txt、file-offer-reference.txt共60个向量，由Python独立生成Base64和预期字节，再与原始Hex/Base64编码解码比较，四条方向全部一致。六组Windows实际ShareInfo参考的legacy元数据通过原始接收解析器，中文/emoji、空文件、0x100000001大小、目录、多附件均匹配。image.legacy解析为1个普通文件、0个剪贴板图片，正好证明图片语义差异。结果在build/task13c/offline.log，原构建日志baseline-build.log，均为本地忽略文件。

这不是UDP/TCP、解密/验签、保存/取消、目录体或图片解码测试。IPDict向量只用于字节编码，不代表原版IPDict支持。原始共享引擎已有协议测试继续保留，本次没有重复运行不相关基线。

## 兼容矩阵与复用判定

| 项目 | 上游原Mac实现 | 当前LanTrans合同 | 本轮结论与处理 |
| --- | --- | --- | --- |
| 发现帧 | MessageCenter::makeEntryMessageData、processReceiveMessageBuffer，传统v1/UTF8元数据 | WirePacket/DiscoveryWire，Windows仍有v1 | 有共同帧基础；真实广播/应答仍待13C2，复用发现流程候选 |
| 联系人身份 | MessageCenter用户名/指纹，UserInfo::isEqual按用户名和主机名 | DeviceIdentity的LT3稳定token；EngineService::Peer对非token仍有兼容fallback | 不断言原版一定无法显示联系人；产品稳定身份/信任仍需薄适配 |
| 聊天 | v1 RSA/AES/SHA256、Hex/Base64；selfSpec未启用IPDict | Windows现代IPDict与v1双路径，Mac主要现代聊天合同 | 字节编解码通过，整条加解密/签名和回执未测；原版不得宣告尚未实现的IPDict能力 |
| 文件offer元数据 | 原MessageCenter附件解析 | 现有Windows ShareInfo参考 | 六组legacy解析通过，可直接复用解析/展示对象；IPDict层沿用现有实现 |
| 文件请求/文件体 | processAttachmentRequestBuffer、downloadThread为传统明文请求，sendFileData直接流 | Windows StartRecvFile按身份/能力选择加密请求/体；MacFiles执行信任、签名、offer授权 | 不能直接替换LanTrans加密附件路径；复用UI/任务/目录流程，保留现有保护层与适配 |
| 目录 | sendDirectory与download:dir递归头/返回父目录/文件内容 | FileWire.h明确当前严格单普通文件子集，目录仍需集成 | 成熟目录遍历/界面优先复用；目录流+现有加密层适配和路径/取消边界仍待做 |
| 图片 | IPMSG_FILE_CLIPBOARD=0x20，接收/显示与clipboardPos | Windows图像位0x01000000、普通文件模式，且EngineService要求LT3源；Mac受限预览 | 实测LanTrans图片offer被当普通文件；图片意图需映射，不能视为原版双向图片已兼容 |
| 现有Mac请求缺口 | 上游类别已有Hex/Base64，但不是LanTrans受信附件请求入口 | MacFiles::parseLegacyRequest仍限0x41900004/Base64，任务12E2待完成 | helper可借用不等于已修复12E2；本轮不触碰其已有三个未提交测试修改 |

源码定位：upstream/ipmessenger-macos/src/MessageCenter.m的makeEntryMessageData、sendTo、processAttachmentRequestBuffer、sendDirectory、downloadThread、parseReceivedAttachments、parseAttachmentBuffer；UserInfo.m::isEqual；core/EngineService.cpp::Peer及接收图片判断；upstream/ipmsg-master/src/recvdlg.cpp::StartRecvFile；platform/macos/MacFiles.cpp::parseModernRequest/parseLegacyRequest；shared/engine/FileWire.h。均为仓库现有代码静态依据，不把注释或能力常量当实现。

## 推进建议与交接

13C1支持优先复用原生附件元数据、任务/进度、目录遍历/窗口流程。完整引擎替换仍需额外适配身份/信任、现代聊天与加密附件；继续保留两种组合供13D决策，不在此阶段直接改生产路径。

Windows请审本矩阵及测试调用边界，尤其确认无CAPFILEENC时Windows请求选择、非LT3联系人兼容与图片位限制。反馈带LanTrans/13C1、审阅SHA及接收/需改项。13C2另派真实发现/聊天最小验证；附件仅在既有保护合同满足时推进，否则记差异，不能把明文传输当LanTrans保护合同通过。13C整体未完成，不提前进入13D正式选型。

## 13C2现场后补充更正

原“联系人身份”项仅覆盖core::Peer fallback，未覆盖WPF显示门槛。固定源app/Program.cs:241/247在本地deviceId非空时过滤非device-格式联系人/消息，原版Mac身份不满足。因此不能据原生fallback建议原版会在正式GUI显示；无适配的原版候选存在确定阻断。用户本次报告Mac看见Windows但Windows不见Mac，符合该限制，但包是否到达尚未核验。详见task-013c2c-one-way-discovery.md；原60向量/6元数据结果不变。
