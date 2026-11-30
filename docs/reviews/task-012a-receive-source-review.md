# 任务 12A：普通附件接收界面源码审阅

日期：2026-11-30（Asia/Shanghai）。依据：[任务 12A](../tasks/task-012a-receive-source-review.md)。

## 结论与边界

普通附件接收链路已经捕获一般 C# 异常；未从限定的两个文件中找到足以确认“约 0.9 KB JSON 导致 Windows 进程退出”的原因。发现两处可由源码推导的条件性界面问题，详见下文；尚无证据表明用户遇到了这些条件。**本轮没有修复应用，也不将用户故障或实体 GUI 验收标为通过。**

阅读基线为 `6bfe93b28013216d4a04bd8d45564a30c281c8c7`（main）。以下行号均对应此提交，审阅时两个目标文件与该提交无差异：

- `app/Program.cs`：普通附件按钮、`Receive`、`RunOperation`、本文件内相关界面更新及异常入口。
- `app/NativeEngine.cs`：`ReceiveFiles`、`Execute`、委托声明、结果转换与返回内存释放。

本记录仅依据源码阅读。进入任务 12A 后未新增构建、程序启动、引擎调用、网络测试、运行日志或用户文件读取、依赖安装、系统设置修改；原生实现及其他文件内的方法不继续追踪。切换范围前的任务 12 活动不作为本记录的证据，其应用/测试源码修改未纳入本次交付。会话开始前已有的本地修改已另行保存在 Git stash，提交本记录前工作区干净。本轮唯一新增交付文件为本文，不改版本或其他交接文档。

## 调用链

```text
普通入站附件卡：保存附件按钮
  Program.cs:333–359 / 376，异步 Click → await Receive(node)
    Program.cs:484–495
    → 读取 preferences.ReceiveDirectory
    → 如 AskDirectory：打开 FolderBrowserDialog
        取消：直接返回；确定：取得 SelectedPath；using 释放对话框
    → Directory.CreateDirectory(directory)
    → await RunOperation(() => core.ReceiveFiles(messageId, directory))
        Program.cs:497–500
        → NativeEngine.ReceiveFiles，NativeEngine.cs:115
        → Execute，NativeEngine.cs:89–94
          → await gate.WaitAsync → 检查 disposed
          → Task.Run：调用 LT_ReceiveFiles 委托 → Result(pointer)
              委托/绑定：NativeEngine.cs:24 / 54 / 67
              Result：NativeEngine.cs:74–86
          → finally gate.Release
        → 正常返回 true；普通异常 → Notice → false
    → 仅 true 时清空 messageSignature，await Poll()
      Program.cs:222–227
      → Snapshot → ApplyState → UpdateContacts / UpdateConversation
        Program.cs:230–294 / 304–374
      → 从后续快照的 transfer / bytes / totalBytes 更新按钮、状态和进度
```

`ReceiveFiles` 的成功返回没有被直接用作“文件已保存”证据：`Task<XElement>` 通过 `Func<Task>` 等待，结果 XML 在此界面调用点被丢弃；真正的完成标签取自后续快照的 `transfer == "complete"`（`Program.cs:360–368`）。引擎返回成功究竟表示开始接收还是已完成，不能从本轮阅读范围内确认。

`Poll` 在已经轮询、退出、预览或引擎未运行时直接返回（`Program.cs:223`），因此点击后的刷新不一定立即发生。普通运行下另有 900 ms 定时轮询（`Program.cs:170–171`），不能仅凭即时未刷新判定传输失败。

## 普通异常、返回值和资源释放

| 环节 | 源码事实 | 结论与限制 |
| --- | --- | --- |
| 选择目录、创建目录 | `Program.cs:485–495` 的 try/catch 覆盖对话框、目录创建、调用和后续 Poll；取消选择在第 489 行直接返回 | 路径/权限等普通异常会显示“无法接收附件”；取消不会进入引擎。默认目录的有效性由目录创建及其异常反馈体现，未审阅偏好设置实现 |
| 引擎调用 | `Program.cs:497–500` 等待整个 operation 并捕获 `Exception`；`NativeEngine.cs:89–94` 在工作任务中执行调用与解析，并在 finally 释放 gate | 普通托管异常通过 await 回传，界面显示错误并返回 false；同一 NativeEngine 的调用串行化。串行化不等于界面禁止重复点击，原生侧是否拒绝重复接收仍未知 |
| 空返回及错误 XML | `NativeEngine.cs:75` 对空指针抛出异常；第 83–84 行解析 XML，`ok="0"` 转为 IOException | 解析失败和显式失败可进入上述 catch。这里只拒绝明确的 `ok="0"`，没有验证根节点或要求 `ok="1"`；无 ok 的其他合法 XML 会正常返回。原生返回合同及是否会出现这种响应未确认 |
| UTF-8 返回数据 | `NativeEngine.cs:77–83` 扫描 NUL、限制长度、复制并解析 UTF-8 XML | 这是引擎返回 XML，不是 JSON 附件解析。扫描依赖原生指针可读且有终止符，16 MiB 上限不等于已知分配长度；无法仅凭包装层证明原生分配/终止正确或错误 |
| 返回内存 | `NativeEngine.cs:76–86` 在非空指针分支的 finally 调用一次 `LT_Free(pointer)`，涵盖复制、解码、解析、ok 错误路径 | 未发现此包装层明确的漏释放或重复释放。原生调用未返回时不会进入 Result；LT_Free 的实现和分配器配对尚未确认，不能据此保证原生内存安全 |
| 界面更新 | `Program.cs:225–227` 捕获 Poll 中的异常，改连接标签并在 finally 清 polling；`Notice` 在第 502 行更新提示栏 | 更新失败可被显示成“核心连接已断开”，因此该标签不能区分 Snapshot 失败与本地渲染失败。原始异常细节在 Poll 的 catch 中没有保留 |

对话框的 `using` 在进入引擎调用前结束（`Program.cs:488–491`）；所选目录是字符串，不借用已释放对话框对象。`Execute` 的 `finally` 也覆盖调用/转换抛出的普通异常，没有发现正常异常路径遗漏释放 gate。

`Program.cs:726` 另有 DispatcherUnhandledException 处理，显示消息后设置 `Handled=true`。这不是对所有进程终止情形的保证：不能据此认定非托管故障、原生线程异常或进程主动终止会成为可恢复的普通 C# 异常；这些行为本轮未审阅。

## 可确认的条件性问题

### 1. 保留旧附件名的分支会对缺失的新 files 节点解引用

位置：`app/Program.cs:252–261`，关键行 260。

条件是历史中已存在该消息、旧消息有 `<files>`，而更新消息完全没有 `<files>`。条件中的 `String.IsNullOrEmpty((string)updated.Element("files"))` 在节点缺失时为 true，随后却执行 `updated.Element("files").Value = ...`；此处对象为 null，必然产生 NullReferenceException。存在但内容为空的 `<files/>` 不触发这个空引用，二者需要区分。

这证明界面合并代码对该形状的快照存在处理缺口；本轮没有审阅原生快照生产代码，也没有读取真实快照，不能证明实际会出现该形状。异常经 Poll 的 catch 处理时会使本次更新中止、显示连接断开，而非由此直接证明进程退出。未来若获准修复，可考虑显式创建缺失节点；本轮不修改代码。

### 2. 渲染完成前缓存签名，异常后同样的消息可能不再重绘

位置：`app/Program.cs:310–328`，关键行 312–315、325。

`messageSignature` 在清空面板、逐条生成消息之前就赋值。后续如果抛出异常，Poll 会捕获，但没有回滚该签名。下一次快照和参与签名的数据相同时，`UpdateConversation` 会在第 312 行提前返回，保留空白或部分绘制的面板。

一个可由源码推导、未实际运行的条件例子：选中会话的一条消息 `time="253402300800"`，其数值可通过第 310 行的 Int64.Parse，但第 325 行从 Unix epoch 执行 AddSeconds 会超出 DateTime 范围。该处发生在签名赋值和面板清空之后。再次收到同样数据会命中签名缓存。原生侧是否允许此类时间值不在本轮结论中。

这是更新失败后的恢复缺口，不能证明用户的小 JSON 触发了此条件，也不能证明进程闪退。未来若获准修复，可将签名提交放在渲染成功之后，或在更新失败时失效缓存；本轮不实施。

## 仍缺少的证据与接收状态

- 用户实际退出发生在哪一步：显示卡片、点击保存、目录选择、引擎返回或后续进度刷新；实际运行的 EXE/内嵌引擎版本亦未由本轮确认。
- 是否出现上述缺失节点或渲染异常，以及是否属于普通托管异常；本轮没有读取现场信息，不能将条件性问题写成故障归因。
- `LT_ReceiveFiles` 的内部执行、原生线程寿命、错误返回合同和内存所有权实现；均在本轮范围外，仅标待确认。
- 真正的 Windows/Mac GUI 保存、失败恢复与连续传输结果；本轮没有执行验收。

限定源码中没有按 `.json` 扩展名读取、解释 JSON 正文或依据约 0.9 KB 容量作分支的普通附件接收逻辑；不能因此排除范围外组件的问题，也不能将返回 XML 解析异常等同于 JSON 文件解析异常。

审阅交付完成；故障原因尚未确认，故障未修复，实体 GUI 验收仍待后续独立定义。验证仅为目标源码版本/行号核对、文档链接核对和 `git diff --check`，不以此前任务 12 的运行结果替代本次只读结论。
