# 任务 12C：会话重绘失败后重试回执

日期：2026-11-30（Asia/Shanghai）。任务：[12C](../tasks/task-012c-conversation-render-retry.md)。

## 实现与范围

派发基线：`81be0d8ce8ed4739f247100f8dee399722f4abb7`，包含已接收的 12B 修复、单测及 CI 入口。完整实现提交：**`ecbf2f55c3a361f09a24e8f4bc5145c109e05b34`**。

`app/Program.cs:312–331` 的 `UpdateConversation` 由 `ConversationRenderState.Update` 包住原来的消息面板绘制和 `ScrollToEnd`。新的生产辅助方法位于 `app/ConversationRenderState.cs:5–11`，只依赖系统基础库：

1. 本次键与上次完整绘制的非 null 键相等时，跳过绘制。
2. 调用可能改变面板的委托之前，将缓存键设为 null。
3. 委托正常结束之后，才记录本次键。

辅助方法没有捕获异常，绘制或原有滚动收尾失败仍沿原调用路径传播；失败后没有成功缓存键。这样不仅允许同样内容再次尝试，也允许内容回到较早成功版本时重新绘制，避免旧键命中留下部分面板。原有切换会话、保存附件及清理历史时对 `messageSignature` 的主动失效赋值保持原样。

未改消息内容、时间解析、提示、附件接收或 12B 合并逻辑；未调整身份、签名、原生协议和版本。这里的 signature 仅是界面重绘缓存键，不是密码学签名。没有把“异常后可重试”描述成能修正导致绘制异常的输入本身。

## 独立内存测试

`tests/ConversationRenderStateTests.cs` 直接调用上述生产方法，使用内存中的字符串、计数和模拟绘制委托；不复制生产表达式，不引用或加载 WPF、客户端或原生引擎。九个场景：

| 场景 | 核对行为 |
| --- | --- |
| 正常完成 | 委托执行前键已失效，完成后才记录新键 |
| 相同成功内容 | 只绘制一次，随后跳过 |
| 清空面板时失败 | 键失效，原异常对象继续抛出 |
| 逐项绘制中失败 | 部分结果不被记为完整 |
| 失败后相同内容 | 能再次执行并提交成功 |
| A 成功、B 失败、再回到 A | A 必须重新绘制，不能命中旧成功键 |
| 绘制后收尾失败 | 不提交成功键，同样内容仍能重试 |
| 主动设为 null 或空字符串 | 既有主动失效方式仍触发重绘 |
| 不同内容成功 | 更新成功键，随后相同内容可跳过 |

入口为 `tests/conversation-render-state.ps1`，仅用现有 .NET Framework C# 编译器将生产辅助方法与测试类编成独立程序。生成目录为 `build/conversation-render-state-tests/`，没有新增依赖、权限或系统设置。

在现有 Windows workflow 中新增一个步骤 `Verify offline conversation render retry regression`，执行 `tests/conversation-render-state.ps1`；原 12B XML 单测步骤保持不变。没有修改或新增其他基线步骤。

## 本地与 CI 验证

本机已知脚本执行策略限制保持原样。本轮**没有尝试运行任何本地测试脚本或编译器**，没有更换入口执行受限动作，也没有构建、启动客户端或引擎、收发测试网络数据、读取用户数据或本机运行日志。仅做源码/接线/差异静态核对，`git diff --check` 退出 0。正常 Git 同步/推送和 GitHub CI 状态读取用于本任务交付，不能混同为本机测试执行。

精确实现 SHA 对应的 [CI 46357162046](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46357162046) 已通过 GitHub API 核对：head 为 `ecbf2f55c3a361f09a24e8f4bc5145c109e05b34`，整体 **completed/success**，Windows/macOS 两个 job 及每个步骤均为 completed/success，没有失败、取消或跳过的步骤。

| 验证项 | 实际云端结果与证据边界 |
| --- | --- |
| 新增独立重绘测试 | Windows job `141643832550` 中 `Verify offline conversation render retry regression` 为 completed/success，执行 `.\tests\conversation-render-state.ps1`。该入口编译同一生产辅助方法和测试类，并将测试程序退出码作为脚本退出码；测试程序仅在九项均通过时返回 0。因此成功步骤表明编译及九场景检查成功；未取得逐项 PASS 文本，不能描述成已逐行核对日志 |
| 保留的 12B XML 单测 | 同一 Windows job 的 `Verify offline attachment XML merge regression` 为 completed/success；旧表达式夹具及真实修复八场景继续由既有脚本执行。本轮未改此脚本或用例，也未取得本次逐项输出 |
| 既有 Windows 基线 | Windows job completed/success，客户端构建及核心回归、参考封装、现代聊天、文件流、指纹、portable/C11 与构建上传等现有步骤均success；这属于CI自身已有检查，不是本机运行新增测试 |
| 既有 macOS 基线 | macOS job `141643832344` completed/success，原工具链、共享协议/发现/身份/密码学/聊天、app/Swift模型/包及上传等全部现有步骤success；不是本轮在Windows操作Mac客户端或实体GUI验收 |

API 元数据留在忽略目录 `build/task12c-ci-run.json` / `build/task12c-ci-jobs.json`，不提交云端原始输出或本机材料。

首次在默认工具环境读取 GitHub API 时返回 `The SSL connection could not be established, see inner exception.`；未更改 TLS、证书或系统设置。随后在获准的 GitHub 状态读取调用中取得上述 API 元数据；没有借此执行本机受限脚本。

为核对逐项单测文本，读取上述 Windows job 的云端日志下载接口时返回 **403 Forbidden**，命令退出 1。保留限制，未增加认证、权限或换入口读取。此失败是日志下载失败，不是单测或CI失败；本回执据API步骤结果及已提交入口的退出码约定确认测试成功，不虚构看到 `9/9` 输出。没有额外运行本机测试来填补日志缺口。

## 接收边界

本项只处理面板部分更新后的缓存失效和重试。模拟委托测试不是实际 WPF 窗口或实体 Windows/Mac 验收。JSON 实机退出原因、原生引擎内部行为、真实 GUI 双机及长期恢复仍待后续独立安排；不得因本项单测成功将这些项目标为通过。原有 stash 保留，未恢复此前诊断或修复改动。


## Mac侧接收审核（2026-11-29，America/Los_Angeles）

已快进同步ecbf2f5/db9914b，阅读生产辅助方法、UpdateConversation实际接线、九个单测及CI入口。未发现本任务范围内需返工的问题：开始绘制前清空已完成键，包住面板更新及ScrollToEnd，成功后才提交，原异常继续传播；现有主动失效入口保持。九场景直接调用生产逻辑，涵盖失败后相同内容及返回旧成功内容的重试。

独立API核对原CI46357162046精确head=ecbf2f55c3a361f09a24e8f4bc5145c109e05b34，completed/success，Windows/macOS两项job及每一步success，包括新增重绘单测与既有12B步骤。依据步骤状态及测试返回码约定接收九场景检查，不声称逐行读取PASS日志；本轮未下载日志或重试回执记录的403接口，未重新运行应用/本机脚本/测试。API元数据仅留本机build/macos-task12c-review/ci-result.json。

12C按单点界面恢复修复接收，原始JSON实机退出仍未解决。后续按task-012-closeout.md的三个收口阶段安排，当前仅派发12D入口及材料准备。
