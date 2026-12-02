# 13F3-D5 普通附件能力发布修复

## 实机事实与确定性源码缺陷

UTF8 修复 runtime `1fa580a56df9ca7258101806090cfc9277840786` 现场仍失败。Windows 新审计见 [Issue116](https://github.com/Tinkerzyx/Lan_Trans/issues/116#issuecomment-7329732320)。Mac 保持 PID78080、无重启/清空/重发，只读当前窗口诊断：state3/admitted664/dropped0，accepted1、complete1、rejected1、failed1；未显示 authorized/body/sent/saved/context 撤销分类。当前卡为普通文件失败/超时。这证明请求完整到达后被拒，不能从累计计数还原原帧或断言具体现场 command。

原 `CorePeerDirectory::drainPresenceActionsWithMode` 固定发 `0x03c00000|mode`，遗漏 FILEATTACH(0x00200000) 与 CAPFILEENC(0x00040000)。Windows `core/EngineService.cpp` 因 FILEATTACH 缺失拒绝发送；原 `recvdlg.cpp` 因 CAPFILEENC 缺失选择明文 GETFILEDATA，而 Mac `parseLegacyRequest` 只接受加密请求/加密正文。两向症状与此相符。

另外 `CoreProviders::PublicAnswer` 原发 `0x40500004`，缺 PACKETNO_IV(0x00800000)。即使补 CAPFILEENC，Windows 的正文加密判定仍不成立，其 CBC suite 也不满足 Mac 的 40900004/41900004 合同。因此需要配套修复，不能通过降低 Mac 请求门槛解决。

## 改动

- 复用已有 `publicAnswer(...,0x41d00004)`：RSA2048/AES256/SHA256、IPDict CTR、packet-IV、base64 都已有实现及既有测试；不扩展公钥编码器或密码学实现。
- presence 的 FILEATTACH/CAPFILEENC 只在实际 file lane 准备成功后添加，覆盖 ENTRY/ANSENTRY/NOTIFY；未准备、准备失败、撤销/停止及 EXIT 不声称就绪。
- 文件 lane 就绪/撤销时刷新已知发现目标；丢弃队列及已租用的旧 presence，避免旧能力公告晚到。就绪/撤销这批有界公告优先于文件 round-robin 输出，避免首个 offer 先于新能力发出；控制队列仍有界，原 tick 重试机制保留。
- 保留原 TCP/key ownership、显式身份确认、checked generation/ticket/revision/context、一次 grant、CBC 签名与 CTR 正文要求；不接受明文请求。

## 验证与边界

PresenceTests 使用真实 listener/key/checked lane，核未就绪无能力、准备后实际序列化 ENTRY 带能力、NOTIFY、能力撤销及旧 presence lease 拒绝。保留 UTF8 交替、真实能力下降、45秒到期与旧文件租约拒绝回归。修复前 archive 的新用例确定性失败于旧 presence lease 仍可发送断言（/tmp/f3-cap-before.log）。新实际广播 oracle 进一步捕获准备后首个 offer 可能先于能力公告的排序问题，已在 transition batch 优先调度修正。
新增 `OriginalCoreWindowsFileOracle.py` 观察实际 Mac UDP presence/公钥回复，按 Windows 原 recvdlg/MakeEncryptMsg 能力谓词选择普通请求，生成 CBC 请求后交真实 Mac parser/grant/CTR sender，校验文件 bytes/header/一次性与拒绝矩阵。保留旧 40500004 与无文件位两个反例。它是独立 Python oracle，不能称执行了 Windows 二进制或完成实体互通；最终由 Windows 审阅实际原源码分支并核云端 Windows baseline。

本地实际命令及结果见 handoff 最末节。只有最终修复集中 `ci:full`，不按子项重复云端编译。Windows 审阅接收后再固定新材料与单次合成实体复测；现有现场失败保持 FAIL，其余文件/目录/图片矩阵 NOT_RUN，ZIP 选择问题另列。不合并、关闭或发行。
