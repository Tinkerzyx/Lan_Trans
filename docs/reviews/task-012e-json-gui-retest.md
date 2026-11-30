# 任务 12E：一次合成 JSON GUI 复测阶段记录

日期：2026-11-30（Asia/Shanghai）。任务：[12E](../tasks/task-012e-json-gui-retest.md)。

**当前状态：Windows固定构建及合成JSON已在本机核对正确；正常启动入口被现有PowerShell执行策略拒绝（退出1），客户端未启动，实体复测未执行，不标通过。** 用户已反馈验收包文件放置完成；Mac就绪及现场传输结果仍待确认。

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
| Windows正常启动入口 | 策略拒绝，退出1，停止 | Agent通过规定cmd入口实际调用，脚本在进入正文前被拒绝 |
| 用户自行退出旧实例及其他系统权限 | 未操作/未确认 | 没有强关实例或处理权限提示 |
| 首次完整指纹核对或既有信任状态正常 | 未执行/未反馈 | Agent 未调用指纹工具，未观察现场 |
| Mac 选择普通文件 gui-900.json，只发送一次 | 未执行/未反馈 | 尚无参与者反馈 |
| Windows 出现附件卡片 | 未执行/未反馈 | 尚无参与者反馈 |
| 点击保存、打开目录选择、确认新空目录 | 未执行/未反馈 | 尚无参与者反馈 |
| 传输/完成，或最后可见失败阶段和提示 | 未执行/未反馈 | 尚无参与者反馈 |
| 接收目标存在 | 未核对 | 未读取参与者文件 |
| 接收目标900字节、内容及上述hash一致 | 未核对 | 预期值不当作目标实测值 |
| Windows 进程持续运行或退出 | 客户端未启动；传输期状态未执行 | 启动脚本在进入正文前被拒绝，不当作客户端闪退 |

本轮未采集账号、地址、个人路径、系统日志、转储、用户原始文件或密钥；没有修改应用/系统设置/执行策略、单独调用指纹脚本/网络探针/测试工具或自动重发。规定启动器只尝试一次，已被策略拒绝；原有stash保留。本机材料文件大小/hash核对及文档静态检查（git diff --check退出0）不算GUI复测，尤其不能将发送样本hash当作接收目标hash。

## 下一步与出口

Windows材料来源问题已收口，当前按任务单在启动策略拒绝处停止，不重试、改策略或换启动路径。需派发端根据这一具体限制另行明确后续安排；当前没有继续接收单例的操作条件。后续两端均就绪时，参与者按[操作卡](../gui-acceptance-card.md)只进行这一个普通附件用例，分别反馈最后完成阶段、可见提示、目标是否存在/900字节/hash是否核对，以及Windows是否持续运行。不能把用户反馈记成Agent直接观察；若已操作过，则先记录既有反馈，不自动再发。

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
