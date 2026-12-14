# MAC-INBOX-01：后台接收与一次设备信任

用户约定（2026-12-14）：在线即可接收请求，不依赖当前聊天选择；首次业务请求确认信任设备并记住原Store身份/密钥，同密钥重启不反复确认；符合Windows原规则的图片消息自动缓存，普通文件/目录仍需选择保存位置。不增加逐附件接收/拒绝弹窗。

## 已实现候选

- 启动独立Inbox API，真实绑定TCP后才公告FILEATTACH/CAPFILEENC；UDP发现与Inbox同寿命。
- 原文件引擎增加receive-only listener=-2内部模式，不争抢当前发送服务的TCP accept。各peer有独立context/原密钥/原加密解码器/文件流、最多2后台通道，采用4MiB总字节预算，后台启用时320项（192项用于三通道固定预留），未启用保持原128项；临时待信任报文最多8个/每peer一份/120秒。
- 首次入站业务报文触发一次设备信任，确认仍带peer/key fingerprint/ticket/endpoint；匹配原Store pin的设备自动激活。拒绝本轮ticket不重复弹。原身份/key冲突仍不静默替换。
- Inbox UI/消息/卡片独立于所选聊天。切换联系人复用运行core，不重启发现或撤销后台文件。
- 图片消息attribute IMAGE且PNG/JPEG/GIF/BMP、0<bytes<=50MiB可自动缓存，256MiB预算含在途预留；普通PNG后缀/目录/大图/不支持后缀不自动缓存。缓存文件名校验、随机私有子目录，原流写入/不覆盖语义保留；成功后受限图片解码。
- 普通文件/目录的保存按钮调用Inbox bound API；不需要先发文字/点联系人。所有本地API使用UTF8显式长度和fixed-width类型，wire不变。

## 验证与交接

`LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh`：真实原C内核+Swift model+独立Python签名加密对端；两次新进程同Store，首次显式信任、重启无新提示、不选联系人图片自动缓存精确bytes、普通PNG后缀不自动保存、手动文件精确bytes和Windows原目录流保存。仅合成loopback材料，未动实机用户文件。

最终命令状态/源码SHA由PR回执给出。实机Windows→Mac未选联系人/信任/图片/目录/取消恢复、两个发送者、密钥变化/IP变化、菜单栏驻留以及最终新UI视觉均不能从loopback推定PASS。

下一对象Windows审阅端：核入口监听/能力公告、接收-only模式、context撤销/Stop顺序、Store pin复用、缓存类型/预算与当前选择分离。先审候选，修复后双方本机换包，一次合成图/普通文件/嵌套目录实机验收；不要求先跑双端CI。版本开发阶段沿0.4.2，功能发布前由build/bump-version.ps1集中一次升版（Mac当前无pwsh，不手改版本）。未合main/发行/替换Applications。


## Windows首轮审阅修正

review6329711991的P1修正：room普通slots仍按60000bytes，lane通过独立参数按64项/1MiB预留；2 inbox+1 outgoing共192项/3MiB，后台启用总320项/4MiB，未启用仍128项，公告转换预算包含inbox。旧provider单租约也是共存阻塞，目录专用shared pinned lease最多3个且引用计数释放，旧exclusive入口合同保持。新增原目录同runtime两peer/两inbox/发送通道双顺序/重新prepare/Stop释放自动断言。该测试为生产通道创建/停止，不虚构两个peer正文都完成的吞吐矩阵。

P2修正：InboxMessage保存Date，FileCard更新保留初始Date；所有来源（所选普通文字/文件、后台文字/附件）用ConversationEntry按时间稳定排序，同peer过滤后逐条呈现，不再分组置顶；后台文字/附件显示底部状态·时间，移除顶部重复发送人。新增F1→T2→F3→发文字→收文字交错排序、peer过滤与终态date保留断言。窗口离线渲染检查不等同真实屏幕交互验收。


R3：父窗口恢复唯一可关闭后台错误提示，默认目录保存失败可“选择其他位置”；不覆盖、命令失败与重试、信任错误模型测试。相同Date排序新增全局到达序号及ID断言。真实合成回环新增state3正文在途切换联系人后继续exact保存（同generation）及拒绝/换key不交付负例。换key自动恢复或显式重新信任入口、多peer完整正文/IP变更及实机仍未完成，详handoff。


## R4 稳定身份与端点迁移

信任主键为现有LT3设备身份+Store pin；名称、IPv4/端口仅为可变资料和连接端点。源端点变化先撤销旧context/停止旧lane/丢弃旧ticket，随后对新端点重新交换并校验原pin，不凭同名自动认人，也不以MAC替代密钥。旧端点报文不能激活新通道。

新增BackgroundConcurrent两个独立key/身份的真实签名加密对端，TCP各发送1byte并同时hold，Swift观察两个state3后共同放行，两个body落盘核exact bytes；同runtime不选联系人迁移其中peer的UDP/TCP端口，用原pin重认证，不弹新信任，随后第三个文件保存并核bytes，Stop清理。受macOS默认loopback仅绑定127.0.0.1限制，该socket试验为端口变更，不冒称真实IPv4变化；独立PresenceTests从127.0.0.1注入到127.0.0.2原生产routePacket路径，验证旧context/ticket撤销、旧源不能复活、同pin新ticket/context建立。实际跨网卡换IP交由真机操作卡。

换钥仍保留拒绝不自动替换pin；显式换钥重新信任入口另行处理，不将其写成已完成。普通改名/换IP不应触发该入口。

R4最终验证：原生完整check-ipmsg-core、后台四进程负正例+双peer真实正文/端口迁移全部exit0；candidate构建/strict签名通过，exe SHA256 61f3ae3b10a15abcb97dabcbc8289d1d1a51eeb5e108505bf3cfd068bd40a289。来自其他端点的EXIT不撤销现有通道。详细命令、失败修正与未测边界见handoff的R4段。下一Windows复审本轮native改动；换钥显式重新信任入口和最终实体测试仍待完成，不安装/合并/云端CI。

## R5 首条来信与未读联系人（2026-12-14）

用户实机确认R4未选联系人时文字与图片已正常收到，提出首页不应无头等待；最终约定：首页第一位已认证来信者自动成为当前聊天，进入聊天后其他peer只在联系人条目右侧显示未读数字，由用户择时打开。首页不混排内容。不按名称/IP选人、不额外信任。

BackgroundInbox仅在新认证文字/新附件卡通知ChatModel，按精确peer ID匹配在线发现行；发现快照稍晚可排队等待第一peer。自动选择复用原同generation connectContact，不重启引擎。当前选择/草稿/发送任务保留；其他来信按项计数，传输state/进度不重复加数，切换成功后清未读；草稿阻止切换则不清未读。数字上限999，视图超过99显示99+，peer映射最多32项。换key入口仍另行待完。


## R6: preserve unread when opening fails (2026-12-14)

Fix the P2 reproduced in PR157 comment7700408640. Requesting a conversation no longer clears unread. A matching kind2 identity event displays the selected peer and then clears its count. Pending selection is not considered read. Failure returns to a retryable home page, retains messages/counts, and pauses automatic opening to avoid retrying on every incoming item. The user can explicitly retry. Each asynchronous selection completion is bound to a UUID and the original generation; stale callbacks cannot roll back a newer selection. Browse-time or mismatched-peer identity events are ignored. No native/wire/Store/Windows/cache changes.
