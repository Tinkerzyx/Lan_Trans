# IPDict 离线签名与封装

任务 6 的共享编排位于 `shared/engine/Crypto.*`，macOS 密码学适配位于 `platform/macos/MacCrypto.*`。只实现离线兼容；不接入生产发现能力、网络聊天、密钥交换或信任持久化。原始协议依据和 Windows 固定输入见 `tests/protocol/crypto-reference.md`，输入文件未重生成。

## 系统接口与构建

使用已安装 CLT 的 Security/CoreFoundation 和 CommonCrypto，无 Homebrew、OpenSSL 或额外用户运行库。RSA 使用 `SecKeyCreateWithData`、`SecKeyCopyPublicKey`、`SecKeyCreateSignature`/`SecKeyVerifySignature`（`kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256`）、`SecKeyCreateEncryptedData`/`SecKeyCreateDecryptedData`（`kSecKeyAlgorithmRSAEncryptionPKCS1`）；随机数使用 `SecRandomCopyBytes(kSecRandomDefault,...)`。AES 使用 `CCCryptorCreateWithMode(kCCEncrypt,kCCModeCTR,kCCAlgorithmAES,ccNoPadding,...,kCCModeOptionCTR_BE)` 和 `CCCryptorUpdate`/`CCCryptorRelease`。

本机 SDK 的 Security/SecKey.h 将这些现代 SecKey 接口标为 macOS 10.12 起可用；CommonCryptor.h 的模式接口为 10.7。检查入口统一 `-mmacosx-version-min=12.0`，链接 `-framework Security -framework CoreFoundation`，CommonCrypto 由 libSystem 提供。这是检查目标，不是最终 Mac 产品最低系统版本声明。实际验证环境 macOS 27.0 arm64、CLT/Clang 21、SDK 27.2；不安装或切换完整 Xcode。

系统 CTR 在低 64 位溢出时不会自动完成协议要求的整个 128 位进位。本适配保存 16 字节大端计数器和块内偏移，在低 64 位边界前结束一次系统调用，再以完整进位后的 IV 重建系统 cryptor，保留分片连续性。AES 本身仍全部由系统实现；没有自行实现 AES/RSA/SHA。Windows 的 `12ff...ff` 边界向量与逐字节分片测试可检测这一差异。

## 密钥与信任

导入只接受完整、规范的 PKCS#1 DER：RSA-2048、指数 65537、明确公/私钥类型；不接受尾字节、截断、非最短长度/INTEGER、多素数私钥、错误指数/位数或 PEM/SPKI/PKCS#8。轻量 DER 检查仅校验编码/范围，系统负责密码学导入。私钥最大 4096 字节，导入后核对系统导出的公钥模数/块长。网络 PUBN/SIGN/EK 均为标准大端，不能直接复制 CryptoAPI 的小端 blob。

`LT_MacCryptoKeyImport` 返回独占不透明句柄，由 `LT_MacCryptoKeyFree` 释放；输入 DER 在调用期间借用，调用后可由调用方清除。没有 Keychain 写入、默认密钥或生产测试身份。公开测试私钥仅由独立测试可执行文件读取。

Verify/Open 必须显式传入调用方已经信任的发送方公钥；内层 PUBE/PUBN 必须与它一致。报文自带公钥不自动成为信任来源。首次信任、换钥、撤销、持久化及重放保护仍需后续会话层处理。

## 精确处理顺序

Sign 完整解析输入，移除已有且必须位于末尾的 SIGN，按原插入槽位 upsert PUBE=0x10001、PUBN=256 字节、EF=0x40000000、EC=0x40500004。重新编码完整 `IP2:<长度>:<内容>:Z` 后作 RSA PKCS#1 v1.5 SHA-256 签名，最后追加 256 字节 SIGN。验签同样移除 SIGN 后重建完整帧，包括重新计算帧头长度，不能简单截断原始包。

Windows 接收审阅修正：EC 是经过签名保护的对端能力声明，按 uint32 范围读取；不要求等于本机声明 0x40500004。Windows SetupRSAKey/GetCapa 的常见完整成功组合为 0x65920006，额外含旧算法/编码/文件能力。是否支持当前包仍由内层 EF=0x40000000、外层 EF=0x00500004 和实际密钥/签名验证决定；接收 EC 不启用其中其他算法。`crypto-capability-reference.txt` 为真实 Windows 方法使用该能力组合生成的四组补充输入，Mac Verify/Open 都必须接受，EC 篡改仍破坏签名。

Seal 先签名，再由系统安全随机数一次取得 32 字节 AES 密钥和 16 字节 IV；随机失败立即失败，无回退。RSA PKCS#1 v1.5 封装密钥，AES-256 CTR 加密完整 signed 帧，无填充。外层严格按 EF=0x00500004、EI=16 字节、EK=256 字节、EB=非空密文排列。Open 拒绝额外、重复、乱序字段及其他套件，完整解密、解析、检查可信公钥并验签，全部成功才交出完整 signed 明文。

外层格式/套件错误可在解密前分类；RSA 解封装、密钥长度、CTR、内层解析/套件/信任/签名的失败统一返回 `LT_C_CRYPTO`。不返回 SDK 错误描述或部分正文。网络层以后也应只呈现通用失败；该状态策略不构成恒定时间或网络 padding-oracle 安全性证明，正式会话层还需要节流和统一响应策略。

## C ABI、输出与资源

公共共享头只包含固定宽度整数、不透明句柄和显式字节长度，没有 Apple/Windows/C++ 标准库对象。C++ 异常在共享入口捕获，内存不足有独立状态。输入/输出由调用方拥有，Crypto 输出必须与输入不重叠，无尾 NUL。每次调用先清零输出的前 `min(capacity,60000)` 字节，失败 written=0；`LT_C_BUFFER` 例外报告所需长度且不交出部分内容。NULL/0 是容量查询；Verify/Open 仍完整认证后才报告长度。Seal 查询/短缓冲只完成签名与尺寸检查，不消耗随机数，不代表随机源或后续封装已执行。

单帧输入、输出均最多 60000 字节，包括完整 IP2 帧头；外层包装开销也计入，不允许仅因为 signed 帧小于上限就发送超限包。共享 IPDict 既有条目数/键长/深度限制继续生效。Sign 输出 signed；Verify 输出移除 SIGN 后的完整 covered 帧；Open 输出完整已验签 signed 帧。

CTR 流对象由 Create/Free 管理，一次 Update 输出长度等于输入，可精确原地处理，累计最多 60000 字节。短缓冲不推进流，密码学错误使上下文失效；失败清零可写输出并设置长度（BUFFER 报所需长度）。流对象不支持并发更新或部分重叠缓冲。

共享工作缓冲和 IPDict 值/序列化临时分配在释放时经 volatile 写清除，覆盖错误路径和容器重新分配；CTR 保存的密钥/计数器在释放时清除。Security 的不可变解密 CFData 立即释放，不能声称能清除操作系统内部副本或 SecKey 存储。调用方仍负责清除其 DER、成功明文和输出缓冲。

生产 CSeal 固定绑定系统 RNG；只有内部隐藏 C++ 函数参数可供独立单元测试注入 RNG 失败，没有 C ABI setter、环境或命令行覆盖。

## 可重复验证

```bash
LANTRANS_CRYPTO_PYTHON=/path/to/development/python bash tools/check-macos-crypto.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' \
  LANTRANS_CRYPTO_PYTHON=/path/to/development/python bash tools/check-macos-crypto.sh
```

包含四组 Windows 真实方法参考、七组 CTR（含全计数进位/逐字节分片）、十七组固定坏包，以及 NULL、容量、DER 类型/截断/指数、RNG 失败、非末尾 SIGN、额外外层字段、原地 CTR 和累计资源上限；真正 C11 源文件单独编译后与 C++/系统框架链接调用。检查每次用新系统随机数生成 `build/mac-crypto-reference.txt`，实际 Mac Open 再验证；独立 Python oracle 核对生成数据和固定坏包。

提交的 `tests/protocol/mac-crypto-reference.txt` 是一次 Mac 生成的公开合成测试输入快照，四组 unsigned/covered/signed 和 CTR 与 Windows 固定值一致，envelope/session_key/iv 为新随机值。不是实际用户抓包或生产密钥。Windows 直接执行：

```powershell
.\tests\export-crypto.ps1 -ExternalVectors tests/protocol/mac-crypto-reference.txt
```

CI 保留原有回归，Mac 加入新检查及 Python 3.13 oracle，Windows 加入共享 Crypto 编排/C11 的严格编译和真实引擎对 Mac 快照的反向验收。Windows 仍无需实现新共享 backend，本轮不替换既有产品密码学。

任务 11 追加兼容入口 `LT_CSealFile`：套件、封装和验证行为与 Seal 相同，仅 signed EC 声明 0x41d00004（运行时可处理 CBC/base64 文件请求）。旧 Seal/Sign 默认及所有固定输入字节不变。`LT_MacFileCtrCreate` 为文件专用有界长流；普通 Create 的 60000 累计限制保持。CBC 只用于 MacFiles 中严格验签的 Windows v1 请求解封装，不作为聊天降级。
