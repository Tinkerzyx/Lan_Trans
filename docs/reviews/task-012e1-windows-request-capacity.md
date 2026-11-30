# 12E1：Windows接收请求容量修复回执

日期：2026-11-30（Asia/Shanghai）。任务：[12E1](../tasks/task-012e1-windows-request-capacity.md)，分工依据：[8abc978双端职责](../task-012e-ownership.md)。

## 实现与边界

派发提交 `8abc9784458d36446de85d22f5a68aa6ed9c657c`。Windows实现提交：**`466366cd483509127e5893b21996d5704f51a60c`**。

本项修复Windows原生引擎的请求输出容量合同；不修改Mac生产代码、网络格式、身份/签名检查、系统策略或信任存储。Mac的12E2由对方实现，不能把Windows单点修复标为双端合流完成。版本仍为0.3.4，不是功能发布。

`MsgMng::MakeRecvPacket`成为`TRecvDlg::StartRecvFile`实际调用的构造入口。它使用现有MakeEncryptMsg/MakeMsg完成生产加密及v1封装：

- 中间加密封装与完整请求均在固定MAX_UDPBUF=32768字节的DynBuf中生成；不再向1024字节栈数组写入。
- StartRecvFile的发送缓冲区也使用同一32768字节容量常量，不增加无界分配。
- 限定GETFILEDATA/GETDIRFILES、主机与加密标志一致性、原有MAX_PATH_U8以内的请求正文；构造后核对包含NUL的完整长度。
- 输出容量不足、分配失败或加密失败返回false，长度归零且输出只置空字符串，不发布部分签名帧。StartRecvFile走已有传输错误/清理路径，不继续发送或截断请求。

保持原有文件体AES初始化、offset/模式、密钥选择及TCP发送行为；没有强制base64、去掉签名或关闭栈保护。

## 最大输出核对

接收请求正文由本机按ID、模式、传输密钥等ASCII字段构造，原数组MAX_PATH_U8=780含NUL。以这个保守上限计算：

| 部分 | 上界（字节） |
| --- | --- |
| 正文含NUL | 780 |
| AES-CBC密文含padding | 784 |
| RSA2048加密会话密钥的hex文本 | 512 |
| RSA2048签名的hex文本 | 512 |
| hex能力字段、分隔符、NUL | 12 |
| 最大hex封装 | 2604 |
| v1版本/32位包号与命令/两个79字节名称/五个冒号 | 184 |
| 完整请求含NUL的保守上界 | 2788 |

该上界小于所选32768字节容量。生产方法仍按原编码器的完整MAX_UDPBUF合同分配，不把现有样本的较小长度当作编码器通用容量。base64较hex短；原有较小RSA/Blowfish分支不扩大这个上界。当前构造入口会在正文超限时失败，不依赖MakeEncryptMsg的正文截断来满足此合同。

## 隔离生产构造回归

新增`tests/protocol/ReceiveRequestCapacity.h`，由已有独立ExportCrypto参考程序的receive-capacity模式运行；`tests/receive-request-capacity.ps1`接入现有Windows CI，在既有export-crypto构建步骤之后执行。

只使用Git内公开的合成测试密钥、内存Cfg/Host/FileInfo与现有参考工具的临时回环socket上下文；不运行应用主循环/窗口，不调用发送、连接或接收操作，不接触用户文件或身份/信任存储。固定测试身份仍只在参考程序构建中注入，不成为产品运行覆盖。

六组主场景为base64、合法hex、已缓存hex公钥能力三种状态，各对应0字节空文件和900字节自建JSON元数据。两种文件大小使用相同请求字段，断言请求长度相同，明确区分请求长度与文件内容大小；没有宣称实际传输了900字节内容。

缓存场景先用真实SignIPDict/CheckVerify验证已有2048位公钥，确认旧能力保留，再使用此Host构造请求；不是只替换编码字符串。每组由真实ResolveMsg/DecryptMsg解开请求，确认SHA256签名、编码位及正文完全一致，覆盖完整构造与反向校验。

输出边界包括：前后保护字节、终止符、精确足够容量成功、少一字节拒绝且不发布部分帧；hex请求实际长度须超过旧MAX_BUF。把旧1024字节容量传给**新的有界构造方法**时安全返回false并保持保护字节，不执行旧式越界写入或以进程崩溃为通过条件。另测最大正文/头部、超长正文拒绝和不支持能力失败。

## 执行结果

本机按任务保留原限制，只做编辑、源码/接线核对及git diff --check（退出0），没有运行测试脚本、构建、客户端或现场复测。实现已经正常提交并推main；提交和推送成功与CI结果待核实是两件事。

初次CI元数据查询返回403 rate limit exceeded，后续核对响应头X-RateLimit-Remaining=0，X-RateLimit-Reset=1796022776（北京时间2026-11-30 15:12:56）。未增加认证、修改网络/系统权限或下载此前受限日志。正常浏览器查询又因工具无法可靠识别当前网页而停止；该限制不表示Git推送失败或本项测试失败。等待额度恢复后补精确CI及步骤结果，尚不预填通过。

### 最终CI核实

额度恢复后已通过API核对原 [CI 46370953108](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46370953108)，精确head为`466366cd483509127e5893b21996d5704f51a60c`，整体completed/success，Windows与macOS两项job及每个步骤均completed/success，无失败、跳过或取消步骤。

Windows job `141687392875` 中新增 `Verify bounded production receive requests with base64 and hex` 成功，实际执行`tests/receive-request-capacity.ps1`。此脚本调用本次编译的ExportCrypto生产构造回归，任一断言失败即返回非零并使步骤失败，因此确认六组构造/解密/签名、编码位、旧能力保留、旧容量安全拒绝、精确/不足容量、保护字节和最大输出边界检查通过。没有下载逐行日志，**没有取得每组实际wire_bytes文本**，不将静态保守上界写成实际测得长度；实际长度由测试断言检查，测试源码会输出但本回执不虚构数值。

Windows既有完整构建、branding、12B/12C、原密码学/聊天/文件流、portable/C11和验收材料生成校验全部success；macOS既有工具链、共享/发现/身份/密码学/聊天、app及打包全部success。macOS成功是未修改的既有基线，不是12E2已经实现或双端现场验收通过。

已核对本次三个artifact均未过期且head_sha一致，配置保留7天：

- [Windows GUI验收包](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46370953108/artifacts/15354482718)：`LanTrans-windows-GUI-acceptance-466366cd483509127e5893b21996d5704f51a60c`，UTC 2026-12-07 07:08:20过期。
- [Mac普通包](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46370953108/artifacts/15354382231)：`LanTrans-macOS-466366cd483509127e5893b21996d5704f51a60c`，UTC 2026-12-07 07:07:48过期；**本包尚不包含12E2修复，不作为最终双端复测包**。
- [Windows普通构建](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46370953108/artifacts/15354168741)：`LanTrans-windows-466366cd483509127e5893b21996d5704f51a60c`，UTC 2026-12-07 07:08:21过期。

API元数据仅留忽略目录build/task12e1-ci-run.json、task12e1-ci-jobs.json、task12e1-ci-artifacts.json。未重新执行本机受限脚本或现场测试，没有下载/运行这些产物。最后只补文档回执，使用skip ci，不冒称文档提交重新运行全部检查。

## 未测与合流

本次容量修复不证明现场唯一写坏点已锁定；没有新现场转储、请求帧或用户原JSON证据。Mac仅接受base64的独立缺口仍需12E2修复，双方合流后再核对同源码两平台包及安排一次定向复测。当前不清缓存/信任、不重发原文件、不提前12F，也不把原CI成功写作用户实机恢复。
