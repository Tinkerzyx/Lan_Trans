# 单文件传输合同与 Windows 实际对照

本合同供任务 11/12 使用，补充 `tests/protocol/file-offer-reference.md` 的六组真实元数据。`tests/ipdict_file_pair.py` 调用实际 Windows DLL，与独立 Python 密码学对端在临时回环端口双向传输合成文件；不是手写协议自测或实体 Mac 验收。运行依赖已有 tests/requirements.txt，用户 app 无 Python 依赖。

## 已执行的两条链路

| 方向 | 附件通知 | TCP 请求 | TCP 返回 |
| --- | --- | --- | --- |
| Windows → 独立对端 | 实际 Windows 签名/加密 IPDict，CMD=0x20，FILE 裸字典列表 | 对端签名/加密 IPDict，非空 CMD=0x60、空文件 CMD=0x62，FLG 含 UTF8/ENCRYPT/ENCFILEOPT | AES-256-CTR 文件字节；0x62 额外包含同流文件头 |
| 独立对端 → Windows | 对端签名/加密 IPDict，FILE 一项 | 实际 Windows **v1** RSA/AES-CBC/签名请求，mode=0x62 | **同一个** AES-256-CTR 流中的单文件目录格式头 + 文件字节 |

每方向覆盖 0、17、65537 字节、中文/空格/表情 basename、二进制和 SHA-256 内容核对。对端请求可拆成 TCP 两次写；接收方向按 997 字节分片连续加密流，覆盖非 AES 块边界。错误 FI 请求必须在返回任何文件字节前被 Windows 拒绝。0 字节也必须完成授权和接收落盘。超时和临时文件/套接字均有界；这些检查没有证明取消、磁盘满、真实两机或目录树已通过。

执行：`python tests/ipdict_file_pair.py`，先正常 build.ps1 构建 Windows DLL。依赖与聊天对照相同；CI 已加入单独步骤。测试只使用随机合成身份/临时 RSA 密钥/临时文件，不提交 Windows 真实密钥、正文或 IP。已有 crypto/file 元数据固定输入保持不变。

## 能力与附件通知

Host 能力包括 FILEATTACH=0x00200000、CAPFILEENC=0x00040000、ENCRYPT=0x00400000、UTF8=0x00800000、CAPUTF8=0x01000000、IPDICT=0x02000000。测试公钥能力 `0x41d00004` 包括 RSA2048/AES256/CTR/packet-number-IV/base64/SHA256；这不是要求把整个值硬编码为唯一合法 EC，继续按任务 6 合同处理完整能力字段。

复用已验证的现代签名/加密封装，FILE 必须放在**加密内层**。FI/FN/FS/MT/FA 的类型和列表格式见元数据合同；每个 offer 的 packet、file ID、目标 peer 和实际打开文件需要绑定。文本送达 ACK 只能表示附件通知送达，不能表示文件已传完。

## TCP 请求与授权

TCP 与 UDP 使用发送端同一数字端口，属于两个套接字。TCP 源端口是临时端口，不能当作身份。首先收全有界帧，验证签名、公钥与已信任身份匹配，再验证 offer packet、FI、目标身份、当前分享状态和重放序列；不得先返回文件后验证。

请求 BODY 数字均为十六进制，AES key 为 32 字节的 64 字符 hex：

- 0x60：`offerPacket:fileID:offset:900000:aesKeyHex:replayPacket`
- 0x62：`offerPacket:fileID:900000:aesKeyHex:replayPacket`

本轮 offset 仅支持 0；不支持断点续传时必须明确拒绝非零 offset。0x900000 = AES256 | PACKETNO_IV，FLG 必须带 ENCFILEOPT=0x800；不得悄悄选择 NOENC_FILEBODY=0x04000000。重放序列使用本次 TCP 请求 packet，仅在所属 offer 内检查；不同 offer 的随机请求号无需全局递增。每份授权只能消费一次，不能给其他身份或 FI 使用。当前 generation 的已结束 offer 标识不得复用；共享状态保留至多 4096 个标识，满后明确要求重连，新 generation 清空历史。Mac 本地 offer 单调分配且不回绕；入站去重同样有界且不淘汰后重新接受旧标识。

**Windows 接收普通文件时仍发送 0x62。** 原 recvdlg.cpp 的协议分支就是如此，不能看到 GETDIRFILES 就拒绝普通文件，或因此提前扩展成目录树产品功能。Mac 需要支持实际 Windows v1 TCP 请求，不能只实现 IPDict 请求后宣称双向互通。

v1 请求以 NUL 结尾，前五个冒号字段为 version、**十进制** packet、UID、HID、**十进制** command。正文为 capabilityHex:wrappedKey:ciphertext:signature；实际对照协商 base64，各二进制字段按 base64 解码。RSA PKCS#1 v1.5 包装 32 字节 session key；AES-256-CBC + PKCS7，IV 为请求 packet 的**十进制 ASCII 后补零至 16 字节**；SHA256/RSA PKCS#1 v1.5 签名覆盖解填充后的完整正文，含末尾 NUL。这里的 CBC 是请求封装，不能用聊天 IPDict 的 CTR 代替；严格校验填充、长度、能力和签名，不能默认接受签名失败或未知旧套件。

## 连续文件流

文件内容使用请求提供的 key，CTR 初始计数块同样是请求 packet 的十进制 ASCII 补零到 16 字节，计数按大端递增。同一连接维持同一个 CTR 状态，不能每次 recv/send/文件头重新初始化，也不能把十六进制文本 packet 用作 IV。

兼容协议的文件流本身没有 MAC 或文件内容签名；SHA-256 是本测试两端的内容对照，不是线上已协商的文件完整性认证。附件通知/请求验签成功不能写成“文件内容已验签”，也不能宣称 CTR 可检测任意内容篡改。新增完整性扩展须另行协商，不能单方面改变 Windows 文件字节格式。

0x60 返回精确 FS 字节，无元数据头。接收方按声明尺寸计数，过早 EOF 是失败；不能依赖正常发送方立即 EOF 才认定成功。

0x62 普通单文件返回一个目录格式头，随后精确 FS 字节；头与内容共同占用连续 CTR 流。头形如 `LLLL:basename:hexSize:hexAttr:14=hexMtime:16=hexCreateTime:`；前四个 ASCII hex 表示**含前缀本身的总头字节数**，不含 NUL。实际 Windows MakeDirHeader 的 size 是 high32 hex + 固定八位 low32 hex，例 `000000011` 仍为 17 字节。必须按 UTF-8 字节长度，不按字符计头长度。普通单文件无需 RETPARENT 尾记录；目录递归留后续任务。

仅信任已验签 offer 中的 basename/size，流头应匹配；任何绝对路径、斜线/反斜线、`..`、NUL、目录/符号链接类型与越界尺寸均拒绝。保存路径由本机用户选择，远端名称不能直接决定完整磁盘路径。

## 本轮发现并修正的 Windows 兼容问题

实际对照发现两个旧上游分支与新协议的衔接缺口，已在派发端修复：

1. recvdlg.cpp 过去只有旧式 `-<digest>` 身份进入加密文件请求分支；补认已有 DeviceIdentity 的 LT3 身份，并在协商支持时为 LT3 使用加密文件体，保留旧身份原有设置行为。
2. mainwinfile.cpp 已验证 IPDict SIGN_OK，却未把证明传给共用 GetAcceptableFileInfo，导致其忽略 ENCFILEOPT。现在与 v1 DecryptMsg 一样传入 LOG_SIGN2_OK；非空字节对照能抓住“返回明文后用 CTR 解密”的错误。
3. 云端加密多附件回归出现首个空文件接收失败；两端对零字节文件立即结束的旧兼容分支也作用于 0x62，而这种响应仍有待接收的文件头。接收端现在必须消费/校验格式头后才保存空文件，避免带未读数据关闭连接；发送端普通空文件 0x62 等待消费完成，原 0x60 和目录树 EOF 行为保留。独立对照补测空文件 0x62 分段读头，实际双引擎多附件同时覆盖接收端。

正常运行中的旧 Windows EXE 不会热更新；实体文件验收前须关闭旧实例并启动含本次修复的新构建。开发核对可用独立输出目录，不能强行结束用户当前进程。Windows 共享核心、旧消息/文件/图片与 branding 回归仍需保持通过。

## Mac 任务 11 实现对应

Mac 已接入同一个原生 app，操作卡、严格子集/资源限制及原生合成观察见 [macos-app.md](macos-app.md)。共享 FileWire 和 C session 文件 API 使用显式 UTF-8 长度/uint64 元数据；MacFiles 独立串行线程流式处理 TCP/磁盘，实际 Swift 桥接的独立密码学对端双向测试覆盖至 64 MiB。文件体沿既有连续 CTR，无新增 MAC，不声称文件内容已验签；任务 12 已补图片专用消息与受限本地预览；目录树、拖放和真实两机仍由后续/派发端接收验证。

## 任务 12 图片与连续授权验证

图片意图来自验签内层 FILE 的 FA：普通文件低位 1 加 `0x01000000`，不是 CMD/EC 的同值位或 clipboard 类型。PNG/JPEG/GIF/BMP，大小大于 0 且不超过 50 MiB；普通 `.png` 的 FA=1 仍不生成预览。发送 0x62 文件头携带同一属性。接收先由用户保存，随后只对本地文件做系统 ImageIO 受限缩略图；内容类型须与原 offer 扩展名一致，解码失败保留已保存原字节，不声称内容已验签。资源边界见 macos-app.md。

确定性 C11 回归在旧共享实现上首先断言失败（新 offer 101/request 12 小于旧 offer 100/request 900000），修复后通过；旧 offer 请求不能取新文件，同 offer 重放、错 FI/身份、过期仍拒绝。实际 Swift session/TCP 独立密码学对端覆盖 20 组交替双向（40 份）、空文件、下降请求号、取消重发、对端 TCP 重启及断开重连；不是实体两机验收。

用户报告 Mac 发约 0.9 KB JSON 时 Windows 接收端闪退。实际 Windows DLL 合成 900 字节 JSON/空 BODY/短 0x62 头探针已在 CI 46288446290 通过，但不经过 WPF 接收界面，没有复现或解决该真实闪退。精确运行构建与 Windows 崩溃栈仍待 Windows Agent 调查，不能以协议探针通过关闭问题。
