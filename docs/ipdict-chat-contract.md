# Windows IPDict 文本聊天接续合同

任务 7 以此为实现输入。依据当前 msgmng.cpp 的 GetPubKey/ResolveDictMsg、mainwinmsg.cpp 的 MsgGetPubKey/MsgAnsPubKey/MsgSendMsg/MsgInfoSub 和 sendmsg.cpp 的 MakeMsgPacket/SendFinishNotify。现有 Windows 产品实现不变。

Windows 已运行 `python tests/ipdict_chat_pair.py`：实际原生引擎与独立 Python 对端在自有回环/临时端口完成公钥协商、双向 IPDict 加密签名文本、重复接收去重、同包重传及回执关联。不是纯编解码器自测，也不是实体 Windows/Mac 跨机证明。脚本仅打印 PASS/失败位置，实际 Windows 公钥和 token 不写入公开源码。它已加入 Windows CI；Mac 可读该脚本作为行为参考，不需在 Mac 加载 Windows DLL。

这里的回环范围指测试对端的显式收发地址；原生引擎仍走既有初始化/发现流程，可能按临时监听端口发出发现广播。本测试没有添加网络隔离或改产品启动行为，不将其描述为整进程的网络沙箱。

## 协商与能力

1. 先与显式目标进行 v1 发现，保留真实 source IP/port、对端 LT3 token；同一设备 ID 为联系人主键。Mac 独立 CHAT DEV 入口就绪后才宣告 UTF8/CAPUTF8、ENCRYPTOPT=0x00400000、CAPIPDICTOPT=0x02000000，原固定/真实身份发现探针不改能力。
2. v1 GETPUBKEY（模式 0x72）正文为十六进制加密能力；ANS（0x73）为 `<hex capabilities>:<hex exponent>-<hex big-endian modulus>`。模数必须 RSA-2048、指数 65537。此交换没有认证签名，不能把它称为设备认证。
3. Windows 可能在收到 GETPUBKEY 时反向请求公钥，需响应但限频，避免往返风暴。Mac 只声明实际已实现的能力（当前本机密码学声明 0x40500004），Windows 声明可能额外含其他位；校验所需 RSA2048/AES256/SHA256 位，不能要求整字段相等。CTR 套件由 IPDict 外层 EF 选择，不要求 Windows EC 必须声明 CTR 位。
4. 收发使用任务 6 的 Seal/Open 和显式可信公钥。首次对端公钥需用户明确接受并固定，后续同设备换钥阻断提示；设备 ID 和来源端点用于路由/匹配，不构成抗中间人证明。生产信任策略尚未完成，开发入口明确是首次使用信任。

## 消息与回执

最小内层：VER=3、PKT（整数包号）、UID（LT3 token）、HID（主机名）、CMD=0x20、FLG（选项）、BODY（显式 UTF-8 字节）。DATE/CVER 等可按现有字段补充。数字按 IPDict 十六进制整数编码，不是 v1 十进制头。

- 正文 UTF-8，保留中文/表情/冒号/LF；UI 输入规则与网络字节规则分开。初期不接受 BODY 内嵌 NUL 或附件/打印/控制消息，不把任意命令当聊天。
- FLG 含 SENDCHECKOPT=0x100，UTF8OPT=0x00800000 和 ENCRYPTOPT=0x00400000；发送 CMD 保持低模式值，选项放 FLG。先签名再 CTR 封装，外层仍为 EF/EI/EK/EB。不得自动降为明文或 v1 CBC。
- Windows 对已接收 IPDict 消息实际返回 **v1 RECVMSG（0x21）**，正文是原 PKT 的**十进制文本**。其 v1 头部包号是回执自身编号，不能误作被确认的消息编号。
- MsgInfoSub 还可从字典 RPN 读取关联包号，最小 Mac 版本先支持已经实测的 v1 回执路径；不宣称所有字典回执格式均验证。
- 出站“已送达”至少匹配待发包号、当前对端身份以及实际发送时的 source endpoint；无关来源、旧包、未知包不能完成其他待发消息。v1 回执本身未签名，只代表传输确认，不是已读或密码学收件证明。
- 重试同一逻辑消息应保持同一 PKT、正文和缓存封装，限定次数和总时长；不能每次重试生成新消息 ID。Windows 脚本故意不立即回应第一包，已验证同包重试，然后用正确回执结束发送。
- 重复有效入站 `(sender device ID, PKT)` 仅显示一次，重复包应再次回执。未知/验签失败包不显示、不生成成功回执；相同键但不同正文不合并成第二条合法消息。

## 此轮证据边界

当前检查已证明 Windows 可与一个独立实现进行实际 IPDict 文本交互，Windows 的真实 EC 与固定测试能力不同仍能正确验签。Mac 会话状态、套接字接入、持久密钥/首次信任、用户 CHAT DEV 入口及实体机双向聊天由任务 7 接续，不提前宣告完成。
