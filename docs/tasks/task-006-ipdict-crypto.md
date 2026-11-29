# 任务 6：IPDict 签名与加密的 Mac 离线实现

状态：**Windows 派发端接收通过并归档（2026-11-29）。** 原实现 `b3d99b5` / 回执 `fa8cb33` 已完成本机反向验收；EC 兼容问题已修正，补充回归和最终双平台 CI 通过，见文末。下一独立任务为任务 7，本任务不扩大为跨机聊天通过。

派发端最终验证：实现 `b52c981`、测试关联修复 `5ecfcde`，本机 Windows/独立 Python 双向检查通过，[双平台 CI 46195599614](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46195599614) 全部 success，新增真实引擎参考步骤已实际执行通过。后续仅记录结果的文档提交不重复触发 CI。

## 目标与输入

在保持 Windows 正式产品行为的前提下，交付可复用的共享 IPDict 签名/验签/加密封装/解封装逻辑，以及基于当前 macOS SDK 的密码学适配。本项先完成离线双向兼容，下一项接入聊天会话/回执及用户入口，不在此项中直接改变发现能力位或开启不完整的聊天功能。

已准备文件：

- `tests/protocol/crypto-test-keys.txt`：两组**公开测试专用** RSA-2048 私钥/公钥，CryptoAPI blob 和 PKCS#1 DER，不能进入任何生产身份/默认密钥。
- `crypto-reference.txt`：实际 Windows 方法的四组双向完整参考，包含精确签名覆盖帧、signed/envelope/session_key/iv，以及七组 CTR 边界向量。
- `crypto-negative.json`：17 组确定性坏包及调用类型/失败类别，含解密后仍是合法 IPDict、但签名已失效的正文篡改。
- `ExportCrypto.cpp`、`verify_crypto_reference.py`、`tests/export-crypto.ps1`：来源、独立核对与 Windows 反向验收。不要为适配新实现重写固定预期或重生成密钥。

这些是合成输入下真实方法的结果，不是用户抓包。材料与算法以参考说明及当前 msgmng.cpp/aes.cpp 为准；发现能力、Windows 版本和身份规则不变。

## 实现安排

1. 把字典处理、精确签名覆盖重建、封装字段和完整验证流程放在 `shared/engine/`；系统密码学调用放在 `platform/macos/`，公共共享头不包含 Apple/Win32 类型。允许内部平台适配/回调，固定宽度 C ABI、显式字节长度、所有权和缓冲区查询语义须写清楚；C++ 异常不得跨边界。
2. 沿用已安装 CLT/SDK，优先核实系统 Security/CommonCrypto 是否能满足所需接口，并记录实际 API、算法常量、密钥导入格式、最低构建范围和链接项。不要自行实现 RSA/SHA/AES，不因本项安装完整 Xcode、Homebrew、OpenSSL 或额外运行库。若确有无法完成的算法接口，先完成可独立工作的部分并说明具体缺项，不切换线协议。
3. 支持 RSA-2048/指数 65537 的本项测试密钥，标准 PKCS#1 v1.5 SHA-256 签名、PKCS#1 v1.5 会话密钥封装、AES-256 CTR。不得把 v1 的 CBC/填充或包号 IV 用到这里。线上 PUBN/SIGN/EK 为大端；DER 导入与 CryptoAPI blob 的差异应在适配边界处理。
4. 验签必须重建 SIGN 之前的完整 IP2 帧，保留顺序；SIGN 必须恰好一项且在末尾。显式传入调用方当前信任的对端公钥，校对内层 PUBE/PUBN；不能把报文自己携带的任意公钥自动当成已认证身份。公钥交换/首次信任/持久化由后续任务处理，本轮不伪称已实现设备认证。
5. Seal 使用系统安全随机数生成会话密钥和 IV，失败则报错，无固定/弱随机回退；固定向量的 RNG 注入仅限独立单元测试，生产 ABI/命令行/环境不能覆盖。Open 必须完整解析外层、校验套件和长度、解密、完整解析内层并验签后才返回成功/明文。
6. 初期只支持上述确切套件；外层 EF=0x00500004，内层 EF=0x40000000。拒绝未知外层字段/能力、缺失/重复键、SIGN 位置歧义、尾字节/截断、错误密钥/字段长度。资源先按单帧最多 60000 字节、明文/密文受界限约束，确保完整 UDP 帧可容纳；先检查算术/分配边界。不要沿用 Windows 某些宽松解析来绕过错误。
7. 输出必须在失败时按约定清零/置空，不返回部分正文。底层状态可分类为参数/格式/不支持/资源/密码学失败，但面向网络或日志不得泄漏 RSA padding 细节、私钥、会话密钥或真实用户正文。敏感临时缓冲区及时清理，清理方法需不被优化消除。

## 自动检查和反向输入

- 全部四组 Windows 样本：解封装/验签成功，明文 signed/unsigned 字段和覆盖数据精确匹配；使用对应测试私钥重新签名应逐字节等于固定 signed。七组 CTR 向量含非整块、跨计数进位及分片延续。
- 全部十七组负样本失败，输出无可用正文。补充资源上限、空/NULL/缓冲区不足、错误 DER/密钥类型、随机源失败等入口边界，不能只覆盖自编码/自解码。
- 新建 `tools/check-macos-crypto.sh`，跑正常、适用的 ASan/UBSan 和真正 C11 调用；共享编排应可在 Windows 编译，保持现有两平台工具链/portable/身份/launcher 回归。将本项检查接入 Mac CI，不上传真实身份/用户日志。
- 用本项 Mac 实现和公开测试私钥**独立生成** `build/mac-crypto-reference.txt`，格式与 Windows 正样本一致，四组所有字段及 CTR 结果齐备。固定 unsigned/signed/covered/CTR 应一致，envelope/session_key/iv 使用新随机值、允许不同；不得简单拷贝 Windows envelope 冒充生成。
- 同一输出用真实 Mac Open 验证，并以独立 Python 验证器检查（需要 cryptography 时复用已有开发 Python 环境或 CI 的测试环境，仅开发检查依赖，不成为用户运行依赖）。把这一份小型合成文件放在 `tests/protocol/mac-crypto-reference.txt` 随回执提交，明确测试生成来源，供 Windows `tests/export-crypto.ps1 -ExternalVectors ...` 直接执行；禁止提交真实设备密钥/报告。

## 回传与接收

先完成本机代码/测试和双平台 CI，再回传提交号、命令/退出码、依赖增量、算法/API/资源边界、日志位置及未覆盖项。原始日志放忽略的 build/。不预填 Windows 本机结果，不宣告网络聊天成功；用户本轮无需手动操作。

Windows 派发端收到后直接运行固定回归与 ExternalVectors 反向验收，再接续聊天会话/公钥交换/回执/可参与入口，不让 Mac 等待未交付的本项输入。

## Mac 回传（2026-11-28，America/Los_Angeles）

本机普通与 ASan/UBSan、四组真实 Windows 参考、七组 CTR、十七组坏包、真正 C11 和独立 Python 验证均通过。实现合同见 `docs/ipdict-crypto.md`，实际命令/依赖/修复/日志位置见 `docs/handoff.md` 的任务 6 节。新增 `tests/protocol/mac-crypto-reference.txt` 供原 ExternalVectors 入口直接接收；Windows 固定输入未修改。实现 `b3d99b5` 的 [双平台 CI 46225331151](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46225331151) 已全部 success，新增 Mac oracle、MSVC 共享编译及真实 Windows 引擎对 Mac 样本的反向检查均实际通过。原始结果留 `build/macos-task6-a715ec5/ci-result.json`。Windows 派发端本机接收和网络聊天未预填成功。

## Windows 接收审阅（2026-11-29）

已同步 `fa8cb33`，审阅共享边界、先认证后输出、信任公钥比对、字段/资源限制、系统 RSA/CTR 适配、128 位计数进位补偿、DER 约束和敏感临时值清理。经 GitHub API 独立核实 `b3d99b504e0844094b7923f0811be1bed18d9e13` 的 CI 46225331151 两平台全部 success；Mac 本机/sanitizer 按回执接收，未冒称在 Windows 运行 Mac API。

本机 `tests/export-crypto.ps1 -Python build/test-python/Scripts/python.exe -ExternalVectors tests/protocol/mac-crypto-reference.txt` 退出 0，真实 Windows 方法接受 Mac 四组新封装，独立 Python 验证通过。`tools/check-portable.ps1` 退出 0，旧共享模块运行回归、Crypto C++17 严格编译及 C11 头检查通过；本机默认固定参考回归也通过。日志为 build/task6-windows-external.log、task6-windows-portable.log、task6-windows-fixed.log。

发现并由派发端修正一个进入真实会话前的兼容问题：Verify 把 EC 锁为 0x40500004，而真实 Windows GetCapa 会合并旧算法/编码/文件位（常见完整组合 0x65920006）。现在 EF 仍严格限定本包套件，EC 以受签名保护的 uint32 声明处理，不据它启用别的算法。新增 `crypto-capability-reference.txt` 四组真实方法参考、Mac Verify/Open 成功检查及 EC 篡改/负数/越界拒绝检查，原固定样本和 Mac 快照未改。修正后的 Mac 执行由本轮 CI 验证，最终结果另记。

下一任务输入也已完成：`tests/ipdict_chat_pair.py` 在本机真实 Windows 引擎与独立对端间通过公钥交换、双向 IPDict 加密文本/签名、去重、重传和 v1 回执关联，已接入 CI。见任务 7 与 `docs/ipdict-chat-contract.md`，Mac 无需等待本项输入。

最终修正验证：运行提交 `aff2cb6c5d9b72b050efd7ce28e8bbd4ab0333de` 的 [CI 46227820881](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46227820881) completed/success，Windows 与 Mac 两任务/检查全部 success，已通过 API 独立核实。Mac 新检查实际加载完整 EC 四组输入并验证 Verify/Open、EC 篡改和范围拒绝；Windows 实际引擎固定/Mac/完整能力参考、现代聊天协商/去重/重试/回执和原产品回归均通过。记录为 build/task6-ci-final.json；本机最终固定/完整能力检查与修正后的 MSVC/C11 为 build/task6-windows-final.log、task6-windows-portable-final.log，退出 0。原 Mac sanitizer 依据回执，派发端 EC 小改后的 Mac 验证为本轮普通 CI，不冒称新跑了 sanitizer。后续纯记录提交 skip ci；任务 6 按此范围接收归档。
