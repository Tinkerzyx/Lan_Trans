# 任务 12B：附件列表节点合并修复回执

**最新状态：云端八项XML单测及双平台CI已通过，单点缺陷修复已接收。下文保留交付时本地执行受限的记录，最新验证见文末。**

日期：2026-11-30（Asia/Shanghai）。任务：[12B](../tasks/task-012b-attachment-list-merge.md)。

## 交付与状态

派发基线 `1cb03432cdc72b158f9ba68b5d2a8da3af1911ba`，所含 12A 审阅基线为 `03302b56759364c623db30619457cc288aadf484`。实现提交：**`fcfe97bbfe9fd87ecf16a37ffd7dac0295cc2b8d`**。

单点修复与独立单测源码已提交；**离线运行验证受现有 PowerShell 执行策略限制，尚无修复前失败、修复后通过的实际单测结果**。不将本项记为自动验证通过，也不将用户 JSON 实机退出或实体双机 GUI 验收记为已解决。

## 改动

- `app/Program.cs:260`：仅将旧附件列表的保留分支替换为 `AttachmentState.MergeFiles(previous, updated)`，仍只对已有历史消息调用；更新消息仍由 `new XElement(node)` 复制。
- `app/AttachmentState.cs:5–8`：生产方法只依赖 `System.Xml.Linq`。旧 `<files>` 存在，且新节点缺失或值为空时，用 `SetElementValue` 设置旧列表文本；节点缺失时创建节点。新列表非空时保留新值，旧节点不存在时不改更新消息。只读取旧节点的 Value，不移动或修改旧 XML 节点；不涉及其他消息字段或状态。
- `tests/AttachmentStateTests.cs`：直接调用同一生产方法，不复制生产表达式。八个内存 XML 场景，以明确的期望 XML 对照结果，并检查旧消息及父节点/原附件节点未修改、未移动、不与更新消息共享附件节点。
- `tests/attachment-state.ps1`：使用已有 .NET Framework C# 编译器、系统 XML 库，仅编译上述生产方法和测试类；生成文件目标为 `build/attachment-state-tests/`。不加载 WPF、客户端或原生引擎。

既有 `build.ps1` 通过 `app/*.cs` 收集界面源文件，新增方法会自然纳入常规构建；本轮仅阅读该收集规则，未运行应用构建。未修改构建入口、CI、版本、身份或签名检查。

## 单测覆盖及执行事实

| 内存场景 | 断言目标 | 实际执行 |
| --- | --- | --- |
| 更新缺失 files，旧列表非空 | 创建新节点并保留中文、多文件名；其他字段保持更新值 | 未执行 |
| 更新 files 为空，旧列表非空 | 保留旧列表，保留更新节点已有属性和位置 | 未执行 |
| 更新 files 有新值 | 新值优先，旧消息保持不变 | 未执行 |
| 旧无 files，更新有新值 | 更新原状保留 | 未执行 |
| 两者都无 files | 不创建节点 | 未执行 |
| 旧无 files，更新为空节点 | 保留空节点及其属性 | 未执行 |
| 旧 files 为空，更新缺失 | 创建空列表节点 | 未执行 |
| 更新值仅有空格 | 与原 IsNullOrEmpty 语义一致，不视为空字符串 | 未执行 |

唯一尝试的测试命令（仓库根目录）：

```powershell
powershell -NoProfile -File tests/attachment-state.ps1
```

实际进程退出码 **1**。Windows PowerShell 在进入脚本前拒绝执行，原始错误的关键文字和类型为：

```text
cannot be loaded because running scripts is disabled on this system.
CategoryInfo          : SecurityError: (:) [], ParentContainsErrorRecordException
FullyQualifiedErrorId : UnauthorizedAccess
```

尝试发生在将旧表达式提取为生产辅助方法、准备记录修复前失败结果时。由于脚本没有进入编译阶段，不能将这个退出码算作缺陷回归失败，也没有任何测试程序的通过/失败输出。随后完成辅助方法修正，未再次尝试执行，没有改策略、增加执行策略覆盖参数或改用其他入口运行同一动作。没有安装依赖或修改系统设置。

本机仅做静态核对与 `git diff --check`（退出 0）；它们不证明 C# 编译成功或单测通过。正常推送如触发原有 CI，其结果应单独核实；本回执未查询或确认新 CI 结果，不引用历史 CI 作为本次单测证据。现有 CI 也没有新增本独立单测入口，不能将普通 CI 成功自动等同于八个场景已运行。

## 剩余事项

后续由具备现有策略许可的开发环境执行上述独立入口，分别取得旧合并行为和修复行为的实际结果；本环境的策略限制继续保留，不要求用户关闭保护。执行验证仍待完成，交接接收方不能据本回执将其预填为通过。

12A 的签名缓存/重绘恢复问题、本机原生引擎内部原因、用户约 0.9 KB JSON 退出原因以及实体双机 GUI 验收均未在本轮处理。未启动客户端或引擎、未做网络收发、未读取运行日志或用户文件。会话开始前保存在 stash 的既有诊断改动没有恢复或纳入此次提交。


## 12B 云端验证与接收（2026-11-29，America/Los_Angeles）

接收生产修复fcfe97bbfe9fd87ecf16a37ffd7dac0295cc2b8d及原回执c0cbc3d。Windows本地策略拒绝脚本的历史事实保持，不要求修改策略，也没有在该电脑更换入口运行受限动作。

补充验证入口20c37cb，将独立XML单测接入仓库现有Windows CI，并加入旧合并表达式的最小测试夹具。首次CI46353553741真实修复用例7/8，原因是空值节点的期望形式与SetElementValue生成形式在XNode.DeepEquals中不同。5971d6a只调整此项期望并注明空值形式，仍检查节点/属性/其他字段/所有权；未再修改生产方法。

最终[CI 46354173951](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46354173951)已独立核对精确head=5971d6a64d6d0aa190dc9c7073a3ee727d60e545、completed/success、Windows/macOS两项job和所有步骤success。新增“Verify offline attachment XML merge regression”实际执行tests/attachment-state.ps1：旧表达式最小夹具在两种缺失节点情况抛NullReferenceException，6/8、预期退出1；真实生产辅助方法8/8、退出0，步骤成功。最小夹具仅摘录旧分支，不是运行完整旧GUI，也不能证明用户闪退已复现。

接收范围：附件列表缺失节点的合并修复、生产接线、八项纯内存XML回归及现有双平台基线。完整结果/API和Windows日志留本机build/macos-task12b-review/。此前c0cbc3d的CI46353002282因后续推送并发取消，不作为验证依据。JSON实机退出原因、GUI两机验收及会话重绘恢复仍未解决，任务12整体不标通过。
