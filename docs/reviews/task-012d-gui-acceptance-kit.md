# 任务 12D：GUI 验收入口与材料回执

日期：2026-11-30（Asia/Shanghai）。任务：[12D](../tasks/task-012d-gui-acceptance-kit.md)。

## 实现与范围

派发基线 `38b600552a7d9c9f4bc9443b1bb045f27129e5a5`；完整实现 SHA：**`6f1f5f8ac279885582e010947f80fd462169aef8`**。产品版本仍为 `0.3.4`，本次不是功能发布。

- `tools/Start-Windows-Gui-Test.cmd` 移除执行策略覆盖，只保留正常的 PowerShell `-NoProfile -File` 和原脚本路径引用。没有增加提权、编码命令、替代解释器或重试路径。错误时说明应保留策略限制，显示提示后退出 1；成功时等待按键以保留地址/指纹输出可见性。原 PS 启动器的指纹核对和旧实例由用户退出的逻辑不变。
- `tools/Start-Windows-Gui-Test.ps1` 仅更新操作提示：普通附件走文件入口，图片消息走图片专用入口，图片先明确保存再检查预览；移除旧阶段“图片暂按普通文件测试”的说法。12E 待接收安排，本轮未执行启动器，包括 InfoOnly。
- `tests/fixtures/gui-900.json` 是自建 ASCII/UTF-8 JSON，恰好 900 字节，只有 synthetic/purpose/payload 测试字段。专属 LF 属性固定跨平台检出字节数；不是用户原始文件。
- `tools/Prepare-Gui-Acceptance.ps1 -SkipBuild` 保留原五份样本，追加该 JSON；生成 `expected-files.json`、`acceptance-build.json`，复制纯界面操作卡。构建清单仅记录源码 SHA、VERSION.txt 版本、EXE 名称/大小/SHA-256、样本清单和操作卡的相对引用，不记录机器路径、地址、指纹或身份。
- 现有 Windows CI 常规检查完成后，将**当次 dist 中的 EXE**复制到 `build/gui-acceptance/`，再复用上述 SkipBuild 入口。新增 `tests/gui_acceptance_kit.py` 校验材料，新建独立 GUI 验收 artifact；原 Windows/Mac artifact、既有检查、固定版本上传动作及只读仓库权限不变。

## 校验内容与执行边界

新增材料检查只使用 Python 标准库，读取本次 EXE 字节、仓库夹具/操作卡/启动卡以及当次生成的清单/合成样本；不启动 WPF、客户端、引擎或指纹工具，不收发测试数据、不读取用户存储。检查覆盖：

1. 清单 sourceSha 等于当次 GITHUB_SHA，版本等于 VERSION.txt；清单仅含规定字段和相对引用。
2. 验收 EXE 与同一 CI 的 dist EXE **逐字节相同**，名称、大小及 SHA-256 与清单一致。
3. JSON 严格 UTF-8 解码后可解析，恰好 900 字节，内容为自建字段与填充。
4. 六份合成样本的具体内容、大小和 SHA-256 均与清单一致，没有额外样本或包内容；操作卡与同源码文档一致。
5. 启动卡没有策略覆盖、提权或编码命令，只有一次正常脚本调用，失败停止；两个含中文的 PS 源文件保留 Windows PowerShell 所需 UTF-8 BOM。

CI 材料步骤的命令为：复制当次 EXE；`tools/Prepare-Gui-Acceptance.ps1 -SkipBuild -SourceSha $env:GITHUB_SHA`；`python tests/gui_acceptance_kit.py --source-sha $env:GITHUB_SHA`。生成内容只在 build/，不将 EXE 或身份数据写入 Git。

本机仅编辑、静态读取/核对、`git diff --check`（退出0）和正常 Git 交付。未运行启动器、InfoOnly、材料脚本、Python 校验或构建，未读取本机地址/指纹/用户数据或运行日志，未修改策略/系统设置、安装依赖、提前进行12E/12F。原有 stash 保留。云端原 workflow 的既有应用/核心回归与本次只校验材料的步骤分别看待。

## CI 与 artifact

精确实现 SHA 对应 [CI 46359702441](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441) 已通过 GitHub API 独立核对 head=`6f1f5f8ac279885582e010947f80fd462169aef8`、整体 **completed/success**、Windows/macOS 两个 job 及每个步骤均 completed/success，无失败/跳过/取消步骤。

Windows job `141651855150` 的 `Prepare and verify GUI acceptance materials without launching client` 和 `Save Windows GUI acceptance kit` 均为 completed/success。材料步骤只执行本回执列出的生成/检查命令；Python 中任何断言失败都会非零退出，workflow 立即返回该码，因此步骤成功确认生成及全部材料检查返回0。确认的检查范围包括900字节JSON解析、六样本内容/尺寸/hash、当次EXE逐字节来源及hash、清单字段/操作卡和启动策略文本检查。未下载云端日志，不虚构逐行PASS输出。

既有12B/12C单测、Windows客户端/核心/协议/文件/portable基线和macOS工具链/聊天/app/包检查分别全部success；它们是CI原有检查，不是本机执行，也不代表现场GUI通过。

以下三个 artifact 均已通过本次 run 的 artifact API 核对实际上传、`expired=false`，并且 workflow_run.head_sha 与上述实现SHA完全一致。名称中的 `<SHA>` 均指完整的 `6f1f5f8ac279885582e010947f80fd462169aef8`：

| 材料 | 实际名称与链接 | API归档大小 | 过期时间（UTC，配置保留7天） |
| --- | --- | --- | --- |
| Windows独立GUI验收包 | [LanTrans-windows-GUI-acceptance-6f1f5f8ac279885582e010947f80fd462169aef8](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349309998) | 4111697字节 | 2026-12-07 05:32:43 |
| 同源码Mac普通zip | [LanTrans-macOS-6f1f5f8ac279885582e010947f80fd462169aef8](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349608758) | 1454060字节 | 2026-12-07 05:31:28 |
| 保留的Windows普通构建 | [LanTrans-windows-6f1f5f8ac279885582e010947f80fd462169aef8](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349489535) | 4103118字节 | 2026-12-07 05:32:45 |

归档大小是artifact API的size_in_bytes，**不是EXE本身的大小**；EXE大小/hash在包内acceptance-build.json，样本大小/hash在expected-files.json。Windows独立包包括EXE、六样本、两清单和操作卡；Mac artifact依据原有上传配置提供 `LanTrans-macOS.zip`，无需混用旧提交产物。

元数据保存于忽略目录 `build/task12d-ci-run.json`、`task12d-ci-jobs.json`、`task12d-ci-artifacts.json`。本轮未下载/解压artifact或重试此前受限日志接口，未增加认证权限；对内容正确性的结论依据本次成功的CI材料检查和对应源码，对上传/期限的结论依据artifact API，不能描述为在本机打开过包或实际运行过EXE/app。

## 操作卡与未测项

新的[GUI验收操作卡](../gui-acceptance-card.md)随 Windows 材料上传；[Mac原操作说明](../macos-app.md)已转到本卡，并将旧完整矩阵标为后续参考。卡中列出同源码包对齐方式、后续获准时只发送一次合成900字节JSON的操作，以及收到卡片/点保存/选目录/传输/落盘/是否退出等待填结果。

所有实机栏仍为**未执行**。PNG 样本可供后续图片消息复测，不表示 PNG/JPEG/GIF/BMP 已实机覆盖；其他文件、图片、取消、连续/新 offer 等矩阵仍留12F。原始JSON退出原因未确认，12D完成仅表示材料就绪；等待接收后再安排12E，不据CI或材料校验宣布真实故障已解决。


## Mac接收审核（2026-11-29，America/Los_Angeles）

已同步6f1f5f8/3666371，核对启动卡、准备脚本、900字节夹具、材料检查源码和CI接线。独立API确认精确head=6f1f5f8ac279885582e010947f80fd462169aef8的CI46359702441 completed/success，两端job及所有步骤success；三个artifact均同源码、expired=false。证据留本机build/macos-task12d-ci.json和macos-task12d-artifacts.json。未下载日志/包或执行本机脚本/应用，材料内容依据CI成功检查，不冒称本机打开包。

按材料准备范围接收，启动策略限制不变。当前只派发12E一次合成JSON复测，实际结果尚未产生。操作卡图片说明已澄清平台差异：Mac图片明确保存后预览，Windows图片按既有本机缓存流程；这不影响本次普通JSON单例，图片仍留12F。
