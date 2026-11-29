# Windows 附件元数据参考（界面开发同期准备）

`file-offer-reference.txt` 是当前真实 `ShareInfo::EncodeMsg` 生成的 v1 列表与 IPDict FILE 列表，用真实 `ShareInfo` 两种解析构造器接收验证，另由 Python 独立解析核对。生成器在 FileOfferReference.h，链接既有完整 Windows 参考工程。没有复制改写 EncodeMsg，没有读取用户文件、构造真实磁盘附件或发起网络连接；这些是固定合成元数据，不是 TCP 传输/磁盘校验成功的证据。

每行 `scenario.field hexbytes`。六组为 empty（空文件）、unicode（中文/空格/表情）、large64（4 GiB+1，测试元数据不截断，不生成大文件）、image（普通文件类型+图片意图位）、directory（目录类型元数据，不是目录流）、multiple（两个附件）。field=legacy 为不带结尾 NUL 的 BEL 分隔列表；field=ipdict 为包含 FILE 的完整明文消息帧，尚未签名/加密。

真实 EncodeMsg 每次安全随机产生 file-ID 基值，同一 offer 内连续递增。固定样本保留一次生成的实际结果，回归只解析核对这些固定值，不要求重新生成随机 ID 后全文件 hash 相等，也不改写既有基础/密码学样本。

## 已确认字段

v1 条目：`decimal-file-id:UTF8-basename:hex-size:hex-mtime:hex-attributes:` 后接 BEL。文件 ID **十进制**，其余数字十六进制；本批文件名不含 v1 的转义字符，不能据此宣称所有历史转义规则已测。

IPDict FILE 是列表，每项为长度标记的**裸字典内容**，不是完整 IP2 帧，键顺序 FI/FN/FS/MT/FA。FI/FS/MT/FA 均为十六进制整数，FN 为 UTF-8 名称，必须用字节长度。低八位 FA=1 文件、2 目录；图片意图是 FA 的 0x01000000，与命令/密码学字段同值位不同。0 字节、超过 32 位的尺寸是有效元数据，不可当错误或截断为 uint32。

完整参考消息 VER=3、PKT=0x1234ab、CMD=0x20、FLG=0x01e00100（CAPUTF8/UTF8/ENCRYPT/FILEATTACH/SENDCHECK），UID/HID/BODY 为明确合成值。此处 ENCRYPT 只是待 Seal 的内层选项，本文件本身不是加密封装；以后接入任务 6 的 Seal/Open，不能把参考直接当已加密数据发送。MT 固定 1700000000。

## 执行

正常 Windows 回归 `tests/export-crypto.ps1` 现在也调用真实 Windows 双解析器及 `verify_file_reference.py`，无需额外编译工程。独立 Python 检查可在 Mac 的既有开发环境运行，不是用户运行依赖：

```bash
python3 tests/protocol/verify_file_reference.py tests/protocol/file-offer-reference.txt
```

明确重生成时先运行既有 export-crypto.ps1 以构建参考工具，再调用：

```powershell
build/crypto-reference/ExportCrypto.exe files-generate tests/protocol/crypto-test-keys.txt build/crypto-reference/new-files.txt
build/crypto-reference/ExportCrypto.exe files-verify tests/protocol/crypto-test-keys.txt build/crypto-reference/new-files.txt
```

keys.txt 位置仅保持原参考工具的调用形状，本模式不读取它；最后一个参数是输出/待验文件。审核并独立解析后再人工替换固定输入，不在 CI 自动更新。

## 后续功能边界

这些输入不阻塞当前任务 10 图形聊天界面。下一文件任务还需 Windows 实际加密 offer、TCP 授权请求/文件体规则、失败/取消/截断和独立双向传输对照，不能仅凭元数据往返就宣称文件功能已完善。当前现有 integration.py/file_pair.py 的 Windows 传输回归保留；新 Mac 接收需路径/重名保护、长度校验、进度/取消/失败反馈，再做实体 Windows/Mac 双向验收。目录流、图片专用意图/预览和大文件各按后续实际合同接入同一个界面。
