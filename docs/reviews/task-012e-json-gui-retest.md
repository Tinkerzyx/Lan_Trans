# 任务 12E：一次合成 JSON GUI 复测阶段记录

日期：2026-11-30（Asia/Shanghai）。任务：[12E](../tasks/task-012e-json-gui-retest.md)。

**当前状态：Windows固定构建及合成JSON已核对正确；在用户更新权限环境并明确要求再试后，原正常启动入口成功退出0，固定验收EXE进程正在运行且有响应，窗口标题正确。** 此前退出1的历史事实保留；Mac同构建就绪及指纹核对仍待确认，实体JSON复测未执行，不标通过。

## 固定材料与证据来源

已同步派发文档提交 `b40cc8a07929da1761510ceedd6d5eccebbff573`。受测应用源码固定为 **`6f1f5f8ac279885582e010947f80fd462169aef8`**，版本 **0.3.4**；后续文档提交不代替这一受测构建标识。

| 材料 | 来源与本轮核对 |
| --- | --- |
| Windows GUI 验收包 | [artifact 15349309998](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349309998)，名称 `LanTrans-windows-GUI-acceptance-6f1f5f8ac279885582e010947f80fd462169aef8`；本轮 API 核对存在、expired=false、head_sha 为固定应用源码，UTC 2026-12-07 05:32:43 过期 |
| Mac 普通包 | [artifact 15349608758](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349608758)，名称 `LanTrans-macOS-6f1f5f8ac279885582e010947f80fd462169aef8`；本轮 API 核对存在、expired=false、相同 head_sha，UTC 2026-12-07 05:31:28 过期 |
| 合成 JSON | 任务单固定 `gui-900.json`，900字节，SHA-256 `c031d3cbdc37699d7c6765bd4bba658b3b41611b5681243b9e742a67123a2508`；此处是**任务规定的预期值**，不是接收目标的实测值 |

材料来自原 [CI 46359702441](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441)，原材料检查/双平台基线证据见 [12D回执](task-012d-gui-acceptance-kit.md)。最初仅核对远端元数据；后续在用户正常浏览器中直接看到三项产物并点击下载，Chrome显示有新下载好的内容。用户随后反馈文件已经放好，Agent完成Windows指定材料的本机核对，详见末节。没有重新运行CI或替换为旧构建；Mac本机材料和就绪状态尚未取得反馈，不能写成两端已就绪。

## 阶段记录

Agent 已向用户询问两端能否配合、是否使用固定同版本材料，以及是否已发送过这一份 JSON；也提供“未就绪”和“策略/权限/指纹受阻”的反馈选项。尚未收到就绪或现场结果时不触发发送。下表不是自动实测，也没有未经取得的参与者反馈。

| 阶段 | 实际状态 | 证据来源 |
| --- | --- | --- |
| 固定两项 artifact 当前存在、未过期、源码一致 | 已核对 | Agent 读取本次 GitHub API 元数据 |
| Windows/Mac 操作者现在可同时配合 | 待确认 | 尚无参与者反馈 |
| Windows已取得固定构建及指定JSON | 已核对 | 用户反馈放好；Agent核对清单、EXE及JSON大小/hash |
| Mac已取得同源码构建及样本，版本/来源一致 | 待确认 | 尚无Mac参与者反馈 |
| Windows正常启动入口 | 当前成功，退出0；此前策略拒绝退出1保留 | 用户更新权限环境并明确要求重试后，Agent再用同一cmd入口成功；未改启动路径或策略 |
| 用户自行退出旧实例及其他系统权限 | 未操作/未确认 | 没有强关实例或处理权限提示 |
| 首次完整指纹核对或既有信任状态正常 | Windows正常入口已显示公钥指纹；Mac比对未确认 | 未另行调用指纹工具；未取得Mac参与者核对结果 |
| Mac 选择普通文件 gui-900.json，只发送一次 | 未执行/未反馈 | 尚无参与者反馈 |
| Windows 出现附件卡片 | 未执行/未反馈 | 尚无参与者反馈 |
| 点击保存、打开目录选择、确认新空目录 | 未执行/未反馈 | 尚无参与者反馈 |
| 传输/完成，或最后可见失败阶段和提示 | 未执行/未反馈 | 尚无参与者反馈 |
| 接收目标存在 | 未核对 | 未读取参与者文件 |
| 接收目标900字节、内容及上述hash一致 | 未核对 | 预期值不当作目标实测值 |
| Windows 进程持续运行或退出 | 当前运行且有响应；传输期状态未执行 | Agent核对进程路径、MainWindowTitle、Responding及窗口清单；未发生JSON传输 |

没有采集系统日志、转储、用户原始文件或私钥，没有修改应用/系统设置/执行策略、单独调用指纹脚本/网络探针/测试工具或自动重发。用户更新权限环境并明确要求再试后，规定启动器成功输出正常的本机连接信息与公钥指纹；这些仅供现场核对，不写入Git。原有stash保留。材料文件大小/hash及进程/窗口元数据核对不算GUI复测，尤其不能将发送样本hash当作接收目标hash。

## 下一步与出口

Windows材料与正常启动已确认。等待Mac参与者确认使用同源码包并完成正常连接/完整指纹核对，再按[操作卡](../gui-acceptance-card.md)只进行这一个普通附件用例，分别反馈最后完成阶段、可见提示、目标是否存在/900字节/hash是否核对，以及Windows是否持续运行。不能把用户反馈记成Agent直接观察；若已操作过，则先记录既有反馈，不自动再发。

如启动策略、权限、指纹、材料来源受阻，记录并停止，不改限制或换路径；如单例失败，停止后交阶段记录，再另派定位/修复任务。本轮不增加原生诊断、日志收集或循环复现。未取得结果前保持待参与，不能宣布12E成功或转入12F。即便后续这一合成单例成功，也不证明用户原始JSON事件或全部场景已恢复。

## 历史阶段：用户请求 Windows 启动准备后的首次核对

用户反馈（非Agent直接观察）：“我不确定是否可以”，希望Agent在Windows端先帮助保证程序统一并启动。此反馈不是Mac端就绪确认，也不是JSON已发送或接收成功的证据。

Agent随后仅检查了指定本机验收目录的文件信息：`build/gui-acceptance/`现有EXE大小为4248576字节，存在旧expected-files.json，但**没有acceptance-build.json**。因此不能确认该EXE来自固定源码6f1f5f8，未启动或重建它，也没有把相同版本号当作同源码证明。

Windows应用清单中未见运行中的LanTrans窗口；这只是当时界面清单的观察，不等于已证明全部后台进程状态。未打开其他应用内容、读取用户历史或结束任何实例。

尝试通过正常浏览器打开固定Windows artifact链接。浏览器清单随后显示该链接已跳转到GitHub artifact页面，标题为 **Page not found · GitHub · GitHub**；创建/绑定页面操作超时，未能取得包或进一步确认页面内容。不能据此认定artifact已删除或过期，也不能推断用户账号权限。没有重试其他下载入口、增加认证或改权限；没有下载/解压新软件、操作认证/安全提示或启动正常GUI脚本。应用尚未启动，未看到启动策略拒绝，不能把过去测试脚本的策略错误写成这次GUI启动已失败。

当前缺项是可追溯的本机Windows验收材料：需由可访问该链接的参与者通过正常浏览器取得固定artifact，将其内容放到操作卡规定的验收目录，再由Agent核对清单和EXE。保持现有文件来源边界，不使用旧EXE或重新构建替代固定材料。正常启动后仍需取得Mac端就绪及一次实际操作反馈；本轮至此没有发送JSON或进行双机通信。

## 后续阶段：固定材料已放好，正常入口被策略拒绝

用户要求再次核实404是否意味着云端没有文件。API查询当时返回403 rate limit exceeded；没有把限流当作文件不存在。随后Agent从用户正常浏览器的仓库Actions页面进入固定run，直接看到Artifacts三项，其中Windows GUI验收包为3.92 MB；点击该行下载箭头后Chrome显示正在下载，随后显示“有新下载好的内容”。此前404原因仍未确认，不认定为包丢失或过期。未重建/重新上传包、增加认证或处理安全提示。

用户随后反馈“这个包里面的文件已经放好了”。Agent只读取指定验收目录的构建清单、EXE文件元数据及合成样本，实际核对结果如下，命令退出0：

- acceptance-build.json的sourceSha为固定`6f1f5f8ac279885582e010947f80fd462169aef8`，version为0.3.4，EXE名称LanTrans-0.3.4.exe。
- EXE实际大小4249600字节，SHA-256为`ac58119d14fc2cc8480ca608c6614d903e21128e9ac364b89fe8483f6d2f0184`，与同目录构建清单一致。
- 发送样本gui-900.json实际大小900字节，SHA-256与任务固定预期`c031d3cbdc37699d7c6765bd4bba658b3b41611b5681243b9e742a67123a2508`一致。这里只是本机发送夹具校验，尚无接收目标可核对。

然后按用户此前要求，通过原规定入口尝试一次启动，实际命令：

```powershell
& $env:ComSpec /d /c tools\Start-Windows-Gui-Test.cmd
```

退出码 **1**。关键可见输出：

```text
Start-Windows-Gui-Test.ps1 cannot be loaded because running scripts is disabled on this system.
CategoryInfo          : SecurityError: (:) [], ParentContainsErrorRecordException
FullyQualifiedErrorId : UnauthorizedAccess
GUI test launcher stopped. If system policy denied the script, keep that restriction and report it to the Agent.
```

拒绝发生在PS脚本进入正文之前，未启动客户端、读取地址、调用指纹工具或建立测试会话。这是启动策略限制，不是Windows接收JSON闪退，也不能据此判断局域网通信或Mac版本。按12E任务单停止，没有提权/覆盖策略、重试脚本、直接改走EXE或其他入口。没有发送JSON、采集系统日志/转储或扩展到12F。

## 最新阶段：用户更新权限环境后，原入口启动成功

此前拒绝后，用户更新了当前工具的权限环境，并明确要求“我给了你全部的权限，你再尝试一下吧”。Agent据此再尝试一次**同一规定入口**，命令仍为`& $env:ComSpec /d /c tools\Start-Windows-Gui-Test.cmd`，没有设置ExecutionPolicy、提权重启或换解释器/启动路径。

本次实际退出 **0**；正常启动器输出连接信息、公钥指纹及操作提示，仅在本机现场使用，不提交地址/指纹。随后只读取进程与窗口元数据，确认：

- 恰好一个进程的路径与`build/gui-acceptance/LanTrans-0.3.4.exe`完全匹配。
- MainWindowTitle为`LanTrans Ver. 0.3.4`，Responding=true，HasExited=false。
- Windows窗口清单也返回该验收EXE路径和同一标题，未读取会话正文或用户历史。

进一步将窗口置前台的界面操作被工具拒绝（未获准接管窗口），没有改用其他界面工具或重试。故本节只确认正常启动与进程/窗口元数据，不声称已接管界面、直接观察会话或确认Mac连接。未发送JSON、未执行保存、目标核对或12F；下一步仍需Mac同源码就绪及指纹核对反馈。此前策略拒绝记录不删除，也不声称Agent修改或解除了系统策略。
