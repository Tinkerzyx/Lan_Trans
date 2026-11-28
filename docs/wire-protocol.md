# LanTrans 现有线协议与移植边界

核对源码基线：`ac88d9f`，产品 `0.3.4`。本文记录已核对的行为，不定义新协议。Windows 引擎不变；XML 快照和 `LT_*` 本机 API 均不是网络协议。

## 两条网络编码路径

`upstream/ipmsg-master/src/msgmng.cpp` 的 `ResolveMsg` 首先尝试 IPDict，之后才走冒号分隔 v1 路径。`sendmsg.cpp` 的 `MakeMsgPacket` 在对端宣告 `IPMSG_CAPIPDICTOPT` 且 `cfg->IPDictEnabled()` 为真时选择 IPDict；否则选择 v1。`cfg.h` 将 IPDict 可用性关联到 SHA-256 签名能力。不能把 v1 测试成功当作全部现代 Windows 双端协议已覆盖。

IPDict 入口为 `InitIPDict`、`EncIPDict`、`DecIPDict`、`ResolveDictMsg` 和 `SignIPDict`。已确认字典字段包括 `VER`、`PKT`、`UID`、`HID`、`CMD`、`FLG`、`STAT`、`BODY`、`NCK`、`GRP`、`FILE`；加密/签名字段包括 `EF`、`EI`、`EK`、`EB`、`PUBE`、`PUBN`、`EC`、`SIGN`。完整序列化、签名覆盖字节、加密封装和固定向量仍待提取；本轮没有实现或宣告支持 IPDict。

## v1 报文框架（已实现解析子集）

```text
1:<十进制packetNo>:<user>:<host>:<十进制command>:<body> NUL <extension bytes>
```

只分割前五个冒号，正文中的冒号保留。低八位 `command & 0xff` 为命令，其余为选项。首个 NUL 分隔正文与扩展；扩展可能继续含 NUL，例如组名之后的 UTF-8 发现元数据。必须保留实际字节长度，不能用 `strlen` 截断整个数据报。

`MsgMng::MakeMsg` 为发现包追加 `UN/HN/NN/GN/VS` 等元数据，为 ANSENTRY 追加 VS。UTF-8 选项 `0x00800000` 与能力 `0x01000000` 含义不同。原 Windows 实现还支持旧代码页转换，本轮解析器只返回原始字节，不做代码页或换行转换。

`shared/engine/WirePacket.h` 提供初始 C ABI `LT_WireParseV1`：输入指针及固定宽度字节长度，输出数值与字节区间，无分配、无 Windows 类型、无 C++ 对象跨边界。区间借用输入，保留包序号原文（IV 用途）、未知选项及全部扩展。它只是严格的帧解析子集：必须有正文 NUL、非空头字段、uint32 十进制数字，最大 65507 字节；不模仿 Windows 的宽松 `atoi/strtoul` 行为，不验证用户身份或 UTF-8，不解密，不读取 socket，不作为整个协议的入口。

## 发现、身份与回执

| 命令 | 低八位值 | 已核对行为 |
| --- | --- | --- |
| BR_ENTRY / BR_EXIT | 1 / 2 | 上线发现 / 离线 |
| ANSENTRY / BR_NOTIFY | 3 / 4 | 上线回复 / 资料通知 |
| SENDMSG / RECVMSG | 0x20 / 0x21 | 消息 / 回执；回执正文为原包序号十进制文本 |
| GETFILEDATA / GETDIRFILES | 0x60 / 0x62 | TCP 文件 / 目录请求 |
| GETPUBKEY / ANSPUBKEY | 0x72 / 0x73 | v1 公钥协商 |

默认 UDP 与 TCP 端口为 2425。设备用户名为 `LT3-` 加 64 位小写十六进制；本地联系人 ID 为 `device-<hash>`。见 `core/DeviceIdentity.cpp`：Windows 以规范化 MachineGuid、可用的 SMBIOS UUID 和域分隔材料计算 SHA-256；机器原值不上网。Mac 机器身份采集方案尚未实现，不能把测试固定身份变成生产设置。该身份不等于认证。

`core/EngineService.cpp` 和 `tests/discovery.py` 约定：同设备改 IP、端口、名称仍保持一个联系人；同名不同 ID 不合并；旧端点退出不覆盖新路由；排除本机 ID；约十秒探测，45 秒无数据置离线，ANSENTRY 反向挑战限频。上述是现有 Windows 行为，本轮解析器没有实现发现状态机。

## v1 加密合同（源码与 Windows 测试证据）

参考 `MsgMng::MakeEncryptMsg/DecryptMsg` 与 `tests/integration.py::encryption_test`：

- 公钥响应正文为 `<hex capabilities>:<hex exponent>-<hex modulus>`。
- 测试覆盖的能力组合为 RSA-2048 `0x4`、AES-256 `0x00100000`、packet-number IV `0x00800000`、Base64 `0x01000000`、SHA-256 签名 `0x40000000`。这些是加密能力字段，不能与同值命令选项混用。
- 加密正文为 `<hex capabilities>:<wrapped session key>:<ciphertext>[:<signature>]`。Base64 由协商决定，源码另有 hex 路径。
- 独立 Python 对端验证 RSA PKCS#1 v1.5 密钥封装、32 字节会话密钥、AES-CBC 与 PKCS#7 填充；IV 在该能力组合下为包序号十进制 ASCII，后补零到 16 字节。
- 无附件时签名覆盖含末尾 NUL 的 UTF-8 明文，RSA PKCS#1 v1.5 / SHA-256。源码在扩展加密时把附件列表 NUL 等加入明文及签名范围，不能把所有密文都解码成单个字符串。
- Windows CryptoAPI 的 RSA 字节顺序适配由源码处理；Python 测试验证线上 Base64 RSA 结果可直接用于标准 RSA 操作。新实现不得再无条件反转线上 RSA 字节。

本轮未生成加密固定向量，未实现 Mac 加密模块；现有 Windows 测试不能在此 Mac 直接运行原生 DLL。

## 附件、图片与目录流

`ShareInfo::EncodeMsg`（`share.cpp`）将附件列表放在正文 NUL 后：

```text
<decimal fileId>:<filename>:<hex size>:<hex mtime>:<hex attributes>:[extensions:] BEL
```

注意 offer 的 fileId 是十进制；TCP 请求中的原消息 packetNo、fileId、offset 是十六进制。`GETFILEDATA` 正文为 `packet:file:offset:`；`GETDIRFILES` 为 `packet:file:`。普通文件回应是实际文件字节，不是 XML，也不能假设一次 TCP read 收完。

目录流由 `mainwinfile.cpp::MakeDirHeader` 产生：头部以四位 hex **字节**长度开头（长度包含这四字节），之后是 `:name:hex-size:hex-attributes:` 和可选时间扩展。普通文件头后紧接 size 字节内容；属性低八位 2 为进目录，3 为返父目录，1 为普通文件。必须支持空文件、空目录、嵌套中文路径、分片头和分片内容；不能以字符数量计算中文头长度。路径安全、完整流状态机、扩展字段及错误截断样本尚待迁移测试覆盖。

`core/EngineService.cpp` 的图片意图位是 **文件属性** `0x01000000`，与命令和加密字段同值位无关。图片仍走普通附件/TCP 路径，生产策略限制为一个不超过 50 MiB 的 PNG/JPEG/GIF/BMP；普通文件即使扩展名为 PNG 也不自动视作图片。目录大小在当前 Windows 版本中为递归逻辑总字节数。加密扩展协商可能把附件列表包入密文，不能总从外层 NUL 后寻找列表。

## 可重复检查与未覆盖范围

```bash
bash tools/check-portable.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh
```

`tests/protocol/v1-packets.txt` 为从现有编码规则和独立对端测试构造的七个固定 hex 样本，**不是 Windows 抓包**：发现、多 NUL 元数据、中文表情/冒号/换行、回执、图片 offer、文件请求、目录请求、uint32 边界。C++ 测试还验证逐字节截断、坏数字、溢出、空字段、空指针和失败输出清零。检查不依赖完整 Xcode。

下一项协议工作：提取 IPDict 及加密附件/目录流的固定字节向量和行为测试，再扩展共享引擎。完整 Windows/Mac 双端发现、加密消息和真实文件互传仍未验收；本轮不宣告协议合同已全部完成。
