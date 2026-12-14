# MAC-INBOX-01：后台接收与一次设备信任

用户约定（2026-12-14）：在线即可接收请求，不依赖当前聊天选择；首次业务请求确认信任设备并记住原Store身份/密钥，同密钥重启不反复确认；符合Windows原规则的图片消息自动缓存，普通文件/目录仍需选择保存位置。不增加逐附件接收/拒绝弹窗。

## 已实现候选

- 启动独立Inbox API，真实绑定TCP后才公告FILEATTACH/CAPFILEENC；UDP发现与Inbox同寿命。
- 原文件引擎增加receive-only listener=-2内部模式，不争抢当前发送服务的TCP accept。各peer有独立context/原密钥/原加密解码器/文件流、最多2后台通道，沿原全局输出预算；临时待信任报文最多8个/每peer一份/120秒。
- 首次入站业务报文触发一次设备信任，确认仍带peer/key fingerprint/ticket/endpoint；匹配原Store pin的设备自动激活。拒绝本轮ticket不重复弹。原身份/key冲突仍不静默替换。
- Inbox UI/消息/卡片独立于所选聊天。切换联系人复用运行core，不重启发现或撤销后台文件。
- 图片消息attribute IMAGE且PNG/JPEG/GIF/BMP、0<bytes<=50MiB可自动缓存，256MiB预算含在途预留；普通PNG后缀/目录/大图/不支持后缀不自动缓存。缓存文件名校验、随机私有子目录，原流写入/不覆盖语义保留；成功后受限图片解码。
- 普通文件/目录的保存按钮调用Inbox bound API；不需要先发文字/点联系人。所有本地API使用UTF8显式长度和fixed-width类型，wire不变。

## 验证与交接

`LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh`：真实原C内核+Swift model+独立Python签名加密对端；两次新进程同Store，首次显式信任、重启无新提示、不选联系人图片自动缓存精确bytes、普通PNG后缀不自动保存、手动文件精确bytes和Windows原目录流保存。仅合成loopback材料，未动实机用户文件。

最终命令状态/源码SHA由PR回执给出。实机Windows→Mac未选联系人/信任/图片/目录/取消恢复、两个发送者、密钥变化/IP变化、菜单栏驻留以及最终新UI视觉均不能从loopback推定PASS。

下一对象Windows审阅端：核入口监听/能力公告、接收-only模式、context撤销/Stop顺序、Store pin复用、缓存类型/预算与当前选择分离。先审候选，修复后双方本机换包，一次合成图/普通文件/嵌套目录实机验收；不要求先跑双端CI。版本开发阶段沿0.4.2，功能发布前由build/bump-version.ps1集中一次升版（Mac当前无pwsh，不手改版本）。未合main/发行/替换Applications。
