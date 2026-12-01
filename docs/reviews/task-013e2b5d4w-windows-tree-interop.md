# D4W Windows 实际目录树流交叉核验

标识 `Tinkerzyx/Lan_Trans::13E2B5D4W::WINDOWS-TREE-INTEROP`，关联 Issue109 / D汇总PR110。
完整base `4bdbaa86b5c9bddd0ea42d7c610746dc65442bf6`。独立draft PR的完整head见发布回执。按现交接安排不加 `ci:full`，整个D收口再集中双端CI和Windows最终审阅；本任务直接交实际代码/材料供Mac继续D4，不逐小步设置接收门槛。

## 原调用入口与测试隔离

`ExportDirectoryStream.cpp` 创建自有临时小树，设置固定源时间1700000000，按实际 `StartSendFile` 使用的字段准备 `SendFileObj` 后反复调用 **原 `TMainWin::SendDirFile`**，其内部实际执行 `FindFirstFileU8/FindNextFileU8` 遍历、`MakeDirHeader`、`OpenSendFile`、`SendFile`、`CloseSendFile`，没有拼合头冒充Windows树流。通过127.0.0.1端口0的本进程TCP对捕获连续输出，reader并行消费；有发送/接收超时、循环/捕获总量上限。

原TMainWin构造会ReadRegistry/建产品组件，因此 `export-directory-stream.ps1` 仅在生成的 **独立测试翻译单元** 中替换该构造/析构，保留真实C++对象生命周期、提供局部Cfg(IoBufMax4096/fileTransOpt0)，不调用正常产品启动/终止、窗口Create、MsgMng、Store或用户设置。接线检查构造/析构唯一且包含预期ReadRegistry/Terminate；原目录/文件发送函数在mainwinfile.cpp中**原样编译**，未改源或模拟producer。原接收对话框只构造、不Init/Create，用子类公开并调用原DecodeDirEntry；没有执行旧实际接收落盘入口。

复用crypto-reference.vcxproj的原链接配置；新MSBuild属性DirectoryStreamReference=true选择单独可执行文件/输出/对象目录和构造隔离源，普通reference保持原选择。仅新测试源使用C++17。没有生产runtime覆盖或新的产品ABI/协议/版本改动，原92源保持。

## Windows实际输出

`tests/protocol/windows-directory-stream-reference.txt` 保存 `tree.stream`（连续原发送明文字节，hex）和 `tree.manifest`（原Windows解码后的规范清单，UTF8 hex）。共66053字节、10条头、7条目录/文件记录；65575文件体字节。实际SendDirFile调用26次，包含多次4096字节读取/发送。

| 相对根目录的路径 | 类型/内容 |
|---|---|
| 根 `目录 资料 👋` | directory |
| `嵌套` | directory |
| `嵌套/empty` | empty directory |
| `zero.bin` | 0 bytes |
| `嵌套/中文 文件.bin` | UTF8 `directory fixture`，17 bytes |
| `嵌套/chunks.bin` | 65553 bytes，第i字节 `(i*37+11)&255` |
| `表情 👋.txt` | ASCII `emoji`，5 bytes |

固定text SHA256：`213d3c425a6056030d8ec0089ca6afff49a32721dd521b58aa937342463a1db7`。
解码stream SHA256：`342122582c7082d460e38a7f59671de1fae7e3fb834b94ac3c4524f2bfafa945`。
Windows原解码manifest SHA256：`68ee52d64a5b411b6f138f4e3fed810bafc29870d4337a83b22f437135c9f46f`。

manifest按完整UTF8路径字节排序，每条目录 `D\t路径\n`，文件 `F\t路径\t十进制size\t文件body的SHA256\n`，包含根目录，UTF8无BOM、LF。这一定义用于上面的树hash，不把整个stream hash误当文件树hash。各文件hash可从manifest读取。四hex头长含自身，文件body从头起点加length开始，按size消费，根return之后不得有字节；空文件不占body。

## Mac实际producer→Windows原解码

直接使用base内 `macos-directory-stream-reference.txt`，text SHA256 `dedbe6612cdbced38b3ab32d706f54fad7a48b0bfe064044888368c4e59257e8`，stream SHA256 `3497aded817b265c8f39020f906c99b28dc9282908096b4324fcb05aa5232ee8`（394 bytes）。本机Windows原DecodeDirEntry消费其全部9头、6条记录和22字节body，根return与全部边界通过；独立Python也核每个文件精确内容。

实测原ConvertShareMsgEscape把双冒号 `::` 映射为 **分号**：Mac源 `a:b.bin` 的wire `a::b.bin` 在Windows成为 `a;b.bin`，5字节ASCII `colon`不变。Mac parser映射为 `a_b.bin`，这是既有端侧命名行为，不能假定两端规范化路径相同。Windows原解码该Mac树的manifest SHA256为 `9614efb236afee0faacfd6e67e3dc7c237c38d3cd0b20a3a263a79be87676404`；其他路径/内容与Mac说明相符。没有为Windows源创建非法冒号文件名。

## 实际命令与结果

Windows PowerShell7仓库根，已有MSVC/SDK/TLib及Python：

```powershell
& ./tests/export-directory-stream.ps1 -UpdateFixtures -Python python
& ./tests/export-crypto.ps1 -Python python
```

最终均退出0。第一条首次产生真实Windows固定流并由原解码器和独立Python验证；第二条完整旧reference（密码学/负向/offer/W1/D1W）加本任务固定/新生成真实Windows流、Mac原流交叉解码与独立内容核验全部通过。正常检查不覆盖固定fixture。临时树仅在build/directory-stream-reference/run-GUID内创建/清理，固定源时间用于生成，未创建大文件或使用用户目录。日志位于本地忽略目录 `build/reviews/task-013e2b5d4w/full-reference.log`。

首次编译因新测试源未启C++17导致filesystem编译错误，已仅对该源指定stdcpp17，重编及上述完整回归通过；无剩余本地测试失败。diff --check通过。`export-crypto.ps1`已接该检查供最终集中Windows CI调用，本草稿不请求逐步全CI。

范围：**真实Windows树发送方向 + Windows原header解码器消费实际Mac树**，不是只有D1W header-only，也不等于Windows RecvDirFile实际目录落盘/产品GUI/实体双机验证。此发送fixture是现有CTR通道之前的明文，obj.aes未设key，没有新增密钥或packet；本任务未执行签名请求协商/认证/CTR链路、强制TCP部分头写或背压。现有密码学回归保持，但不以之代替D4真实加密接线证明。Mac收到本实际流后请接原parser/流/保存层核D4；如最终D还需要Windows实际落盘/取消/加密互测，按具体入口再明确范围，不用这些离线材料宣称全部完成。

无生产客户端/Store/当前LAN/用户目录或用户文件操作，不自动合并关闭发行，图片/B4F/12E2/13F及历史偶发问题保留。
