# D1W Windows 实际目录头参考

交接标识 `Tinkerzyx/Lan_Trans::13E2B5D1W::WINDOWS-EXPORT`，关联 Issue104。
完整 base `214e83d7cb427658060fdab037240479ace6ec09`（PR105 已正式接收，精确 CI46690587958 双端全部 steps 成功）。本分支完整 head / PR / 新 CI 见 GitHub 发布回执。

## 实际入口和证据范围

`tests/protocol/DirectoryHeaderReference.h` 在现有 ExportCrypto reference 工具增加 `directory-generate` / `directory-verify`。现有 vcxproj 直接编译链接未修改的 `upstream/ipmsg-master/src/mainwinfile.cpp` 中 `MakeDirHeader`；输入是测试构造的 `SendFileObj.fdata`，输出是实际原函数的字节。随后由测试子类公开受保护的原 `TRecvDlg::DecodeDirEntry`，用实际原解码方法核姓名、UInt64 尺寸、类型和时间，不复制生成器或解码器。

测试接收对象仅构造、不调用 Init/Create，初始化测试清理状态，核 hWnd 为空；不创建文件接收对象，不加载用户设置、不建立 MsgMng/网络连接、不启动产品或触碰生产 Store。没有修改原92源、产品实现、版本或身份入口。复用现有独立测试可执行文件及其资源/链接配置。

**HEADER-ONLY**：没有执行 `SendDirFile` 遍历/树流，目录关系仅由场景命名表达；没有真实 root/nested/empty 目录或 4GiB 文件。`regular17.body-example` 为单独17字节说明材料，不是捕获或完整目录流，也未通过 SendDirFile 发送。D2/D3/D4 仍需实现/验证目录层级、连续 CTR、实际文件体、根 return 终止、拒绝/取消、不覆盖及失败清理。W1 密码学材料无需重做。

## 固定向量

`tests/protocol/directory-header-reference.txt` 每行是 `字段名 空格 十六进制字节`，UTF8 原始字节、不含 NUL。八个头分别为 root、nested、empty-directory、regular0、regular17、retparent、retparent-times、large64。类型低字节为 regular=1、dir=2、return=3；本组没有额外文件属性位。

| 场景 | UTF8名称 | size | 头字节数（十六进制） |
|---|---|---:|---|
| root | 目录 资料 👋 | 0 | 003c |
| nested | 嵌套 | 0 | 0030 |
| empty-directory | 空目录 | 0 | 0033 |
| regular0 | zero.bin | 0 | 0032 |
| regular17 | 中文 文件.bin | 17 | 003b |
| retparent | . | 0 | 000b |
| retparent-times | . | 0 | 0023 |
| large64 | large.bin | 4294967297 | 0033 |

原 MakeDirHeader 的四位十六进制长度 **包含自身4字节及后随冒号**，单位为UTF8字节；头末尾冒号在长度内，C字符串终止 NUL 不在流内。普通文件体从该头起点加 length 处开始，长度由 size 声明，体不计入头长。root/嵌套/空目录和 return 没有文件体；目录完成应读根 return，不能仅凭 EOF。

Windows 原 size 格式为 high 的 `%x` 紧接 low 的 `%08x`，本组0为 `000000000`，17为 `000000011`，4GiB+1为 `100000001`。不能把头长/size当十进制或字符数。find=true 及带时间return含 `14=6553f100:16=6553f0ff:`（mtime1700000000、ctime1699999999）；无时间return为 `000b:.:0:3:`。不同平台头不必逐字节相同，但实际解析必须正确处理这些长度、扩展字段和类型。

## 实际验证命令与结果

Windows PowerShell 7，从仓库根执行（已有 MSVC/SDK/TLib 和 Python）：

```powershell
& ./tests/export-crypto.ps1 -Python python
```

退出0：重编实际 reference 工具；核版本控制固定目录头与原生成字节相同、原 DecodeDirEntry 逐项一致；独立 Python 对固定及新生成材料核8头/UTF8字节边界/类型/时间/64位size/17字节示例；既有密码学、负向、文件offer及W1固定/新生成回归全部通过。

首次生成及单独复验已实际执行并各退出0（首次生成前先使用现有 vcxproj / MSBuild 编译工具）：

```powershell
& ./build/crypto-reference/ExportCrypto.exe directory-generate ./tests/protocol/crypto-test-keys.txt ./tests/protocol/directory-header-reference.txt
& ./build/crypto-reference/ExportCrypto.exe directory-verify ./tests/protocol/crypto-test-keys.txt ./tests/protocol/directory-header-reference.txt
python ./tests/protocol/verify_directory_headers.py ./tests/protocol/directory-header-reference.txt
```

目录模式沿用CLI占位 keys 参数，实际不读取密钥/创建 crypto 或 MsgMng 上下文。常规测试会在 build/crypto-reference 生成新材料并核验，不覆盖固定fixture。现有Windows CI调用 export-crypto.ps1，会自动覆盖新增模式；本提交新 CI 必须另核，不用父 CI 替代。

独立 Python 只解析真实输出，没有第二个formatter；原解码还与每个测试输入逐项比对，防止仅靠本地两套模拟实现互相确认。当前字段均为Windows合法名称，没有以Linux冒号文件名推断Windows命名行为。Mac审向量/实际入口/证据边界，接收后进入D2目录接收。无用户操作要求，不合并、关闭或发行。
