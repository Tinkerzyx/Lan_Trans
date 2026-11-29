# Windows IPDict 签名与加密参考

这些是公开合成测试密钥下，由仓库现有 Windows 实现直接生成和接收验证的固定样本，不是实际用户抓包。`crypto-test-keys.txt` 中的两个私钥专供测试，允许公开，绝不能用于产品、发布签名或真实身份。没有读取用户消息、注册表配置或生产私钥。产品仍为 VERSION.txt 中的版本，本项不升版。

## 来源与执行

`ExportCrypto.cpp` 链接当前未改写的上游/核心源码，调用实际 `MsgMng::SignIPDict`、`CheckVerifyIPDict`、`MsgMng::EncIPDict`、`MsgMng::DecIPDict` 以及上游 AES。不是另写一份算法代替现有方法。工程使用独立输出/对象目录和单独编译的测试设备身份，不影响正式 DLL。Cfg 只构造和填入测试密钥，不调用读取/写入设置、SetupCryptAPI 或应用消息循环。MsgMng 构造时仅绑定 127.0.0.1 临时 UDP 端口，禁用 TCP；没有发送报文，不启动正式客户端。

先有 Windows 构建基线及 tests/requirements.txt 中的 Python 依赖，再运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/export-crypto.ps1 -Python build/test-python/Scripts/python.exe
```

CI 已有依赖，使用默认 `python`。验证会重新用固定测试密钥签名并逐字节比对、解开存量封装、进行新的随机封装回环，以及用独立 Python cryptography 验签/解密/验证密钥编码和负样本。不要求新的随机 RSA PKCS#1 v1.5 封装密文等于固定值。

正常入口还让独立 Python 对端重新构造签名覆盖帧、签名及随机封装，再调用实际 Windows 方法接收验证，验证方向不是只有 Windows 自编码/自解码。该临时反向输入在 build/crypto-reference/python-peer.txt，不替换固定样本。

`-UpdateFixtures` 为明确的重生成操作：真实随机 IV/会话密钥/RSA padding 让封装随重生成改变，先独立验证再替换正负样本。正常回归与 CI 不调用该选项。原始测试密钥由 `generate_crypto_test_keys.py` 一次性生成，独占创建，CI 不再生成或覆盖密钥。

Mac 实现后需输出相同字段格式的独立生成文件，再执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/export-crypto.ps1 -Python build/test-python/Scripts/python.exe -ExternalVectors build/mac-crypto-reference.txt
```

此入口能用实际 Windows 方法验签并解密 Mac 的新封装，同时 Python 独立验证；输入必须是这些公开测试密钥对应的合成数据。它不会将外部文件覆盖到固定样本中。

## 字段格式与固定样本

每行 `字段名 小写十六进制字节`，`#` 开头为说明；均为 LF。测试密钥字段为 `sender/recipient.private_blob`（CryptoAPI PRIVATEKEYBLOB）、`.private_der`（PKCS#1 DER）、`.public_der`（PKCS#1 DER 公钥），同角色三种形式是同一 RSA-2048 密钥，指数 65537。PRIVATEKEYBLOB 内的大整数是小端；线上字段不是这个 blob。

`crypto-reference.txt` 有四组：`sender-empty`、`sender-utf8-binary`、`recipient-empty`、`recipient-utf8-binary`。前缀角色为发送者，另一个为接收者。各组字段：

| 后缀 | 含义 |
| --- | --- |
| unsigned | 传给真实 SignIPDict 的完整 IPDict 帧 |
| covered | 附加公钥/能力后、SIGN 之前的完整帧，即签名精确覆盖字节 |
| signed | SIGN 为末项的完整内层帧 |
| envelope | 真实 EncIPDict 生成的外层帧 |
| session_key / iv | 测试工具解开封装得到的 32/16 字节；只为公开合成向量的独立比对 |

空正文也是真实 BODY 空值，不能省略；丰富样本含中文、表情、冒号、LF 及独立 TESTBIN 字段的 NUL/非 UTF-8 原始字节。unsigned 的字段顺序由导出源码固定。`ctr.key/iv` 与 `ctr.1/15/16/17/31/32/257` 是上游 AES 的确定性原语向量，明文第 i 字节为 i mod 256；IV 跨进位边界，每字节分片调用也已与单次调用比对。

## 已核对的算法合同

依据 `upstream/ipmsg-master/src/msgmng.cpp` 的上述五个方法与 `aes.cpp` 的 EncryptCTR/DecryptCTR：

1. 签名前删除旧 SIGN，按顺序放入 PUBE（整数 0x10001）、PUBN（256 字节大端模数）、EF（0x40000000，SHA-256 签名）、EC（加密能力）。本参考 EC=0x40500004。
2. 签名覆盖的是**没有 SIGN 时重新打包的完整 IP2 帧**，包含 IP2 长度头、所有既有键、公钥/能力及 `:Z`；不含缓冲区结尾 NUL。附加 SIGN 后外层长度变化，不能仅截去 SIGN 的原始尾字节作覆盖数据。插入顺序必须保留。
3. RSA-2048 PKCS#1 v1.5 + SHA-256，线上 SIGN 是标准大端 256 字节。CryptoAPI 返回的小端签名由现有方法反转一次；Mac 不再反转线上值。
4. 加密前先签名；完整 signed 帧作为 AES-256 CTR 明文，长度不变，**没有 CBC/PKCS#7 填充**。会话密钥 32 字节、随机 IV 16 字节。CTR 从整个 16 字节 IV 开始，按 128 位大端计数递增，分片需延续计数/块内偏移。
5. 会话密钥用接收者 RSA-2048 PKCS#1 v1.5 公钥封装，线上 EK 为标准大端 256 字节，现有 CryptoAPI 适配只在边界反转。
6. 外层依次为 EF=0x00500004（RSA2048/AES256/IPDICT_CTR）、EI=16 字节 IV、EK=封装密钥、EB=密文。外层 EF 与签名内层 EF 不同，也不能与消息命令选项混用。
7. Windows DecIPDict 只负责解开和完整解析，**它本身没有验签**。新组合入口必须继续验签，且成功前不对外返回正文。AES-CTR 自身不能检测篡改。

现有 CheckVerifyIPDict 将最后一项排除并重新 pack 来验签，未先强制 SIGN 在末尾；DecIPDict 也不验证全部外层能力位或未知键。共享实现须明确拒绝这些有歧义/不支持的输入，不照搬宽松之处，也不修改 Windows 能力协商来回避兼容问题。

## 拒绝样本与边界

`crypto-negative.json` 的 17 项由 `verify_crypto_reference.py::negative_cases` 对固定正样本确定性变异，包括正文/签名篡改、SIGN 缺失/变短/不在末尾、替换公钥、不支持 EF、错误 IV/EK 长度、空/篡改 EB、截断/尾字节、错误收发密钥。kind 表示调用验签或解封装验签，所有结果必须失败、不得输出可用明文。reason 是失败类别提示，不强制各系统库的具体错误码一致。错误收件者可能由 RSA 或解封后长度校验拒绝。

Python 是独立密码学/字节核对工具，不是正式共享解析器，也不代替其全部边界/资源测试。负样本描述的是新组合入口的严格拒绝合同，不宣称现有 Windows DecIPDict 单独拒绝每种情况。

目前证明离线签名/封装字节与现有 Windows 方法兼容。尚未交付 Mac 密码学实现、公钥持久化/信任决策、消息状态/重传/回执、真实跨机聊天或附件；v1 CBC 路径仍见既有 integration.py，本批向量专注 IPDict，不将 CTR 套入 v1。

本批交付验证：`b52c981` 实现与 `5ecfcde` 测试收包关联修复的 [双平台 CI 46195599614](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46195599614) 全部通过；实际 Windows 方法、独立 Python 双向生成/接收、四组帧、七组 CTR、十七组拒绝样本均由云端日志确认。未宣告尚未实现的 Mac 密码学或网络聊天已通过。

任务 6 接收补充：`crypto-capability-reference.txt` 采用相同四组格式，由 `ExportCrypto capabilities keys.txt output.txt` 调用真实方法产生；能力取自 SetupRSAKey 的两个密钥级别成功分支，经实际 GetCapa 合并为 0x65920006。EC 是声明字段，额外能力不改变本包的 EF/算法，也不应使共享 Verify/Open 误拒绝；默认 export-crypto.ps1 同时检查该文件。原固定输入及 Mac 快照保持不变。
