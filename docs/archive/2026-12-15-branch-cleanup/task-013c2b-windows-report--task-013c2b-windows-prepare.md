# Historical archive — not current instructions

Archived 2026-12-15. This is a historical receipt/task snapshot, not a current work order or current device/package state. Follow the live development and handoff documents for current work.

Source branch: `codex/task-013c2b-windows-report`  
Source commit: `ed54b165bc3a512aec5c6d97cd457aa36cb1f896`  
Original path: `docs/reviews/task-013c2b-windows-prepare.md`  
Archival form: complete historical document absent from main

---

# LanTrans 13C2B Windows准备回执

交接标识：Tinkerzyx/Lan_Trans::13C2B::WINDOWS-EXECUTE。

状态：准备受限，未就绪。日期2026-11-30（Asia/Shanghai）。执行指令head：36ef89398549eb79f96e80229e50f0d15d93a76b，交接Issue #10 / PR #11。受测源码固定851d8d98e5d4c2649497800d0f515796bd27570b；不能用本回执提交替换受测源码。

## 实际执行与结果

已fetch并阅读13C2B执行卡、13C2操作卡、Mac准备及交接记录，保留现有工作区修改。用`git archive --format=tar`导出固定851d8d9全树到`build/task13c2b/windows-source-851d8d9.tar`，解包到`build/task13c2b/windows-baseline/`，并单独记录完整来源SHA。导出/解包成功，不包含当前工作区未提交文件。

正常构建命令：

```powershell
powershell -NoProfile -File build/task13c2b/windows-baseline/build.ps1
```

实际退出1，SecurityError / UnauthorizedAccess：build.ps1 cannot be loaded because running scripts is disabled on this system。PowerShell未执行构建脚本正文，不能记为编译失败或客户端退出。原始输出留本机忽略目录`build/task13c2b/windows-build.log`。

依任务卡“受限停止”，没有改变ExecutionPolicy、提权、换解释器/入口重跑、安装依赖或转用旧任务12启动器。没有继续启动客户端或寻找替代运行路径。

## 材料、实例与参与条件

| 项目 | 实际状态 |
| --- | --- |
| 受测源码 | 固定851d8d98e5d4c2649497800d0f515796bd27570b已隔离导出 |
| Windows目标版本 | 0.3.4，为任务/源码目标，不是已核验EXE版本 |
| 受测EXE路径/字节数/SHA256 | 未取得本轮可用固定来源EXE，未核验；不沿用旧包或仅凭版本号推断 |
| 引擎DLL来源/版本/hash | 尚无本次构建产物，未核验 |
| CI产物 | 本轮未采用或下载，不虚构run/head/artifact |
| 相关进程 | 构建前`Get-Process -Name 'LanTrans*'`未返回匹配；不是窗口或端口检查通过 |
| UDP/TCP2425 | 未检查；构建入口受限后停止 |
| 唯一正确实例 | 未启动，未核验 |
| 窗口/权限 | 未观察窗口；已确认构建脚本执行受系统策略限制 |
| 参与者/同LAN | Mac回执记载用户同网可配合，本Windows端未新增确认，不当作本机材料就绪 |

是否构建：尝试正常构建入口但脚本正文未执行，无编译产物。是否启动/自动广播：未启动，不发生本轮启动广播。是否发送文字/文件/图片：均未发送。没有进行13C2C、端口主动探测、日志扩大收集、产品修改或版本递增；未强退任何进程。

## 下一接手方与唯一下一步

交Mac协调端收敛Windows准备阻塞：先明确可执行正常构建的环境，或另行安排可追溯固定851d8d9材料方案；本回执不要求修改系统策略，不自动换入口绕过当前拒绝。Windows材料、实例、2425及窗口条件尚未成立，不派13C2C、不要求发送测试文字。Mac准备结果独立保留，不把两端准备或互通标通过。

反馈同步到Issue #10与PR #11；本回执在独立任务分支发布，仅包含本文件，不混入此前未提交评估和handoff。

## 用户更新策略后的重新准备（2026-11-30，Asia/Shanghai）

本节为最新执行结果，取代上方当前“受限/未就绪”结论，先前失败历史保留。用户明确在个人账号设置RemoteSigned并回传结果，要求继续。默认隔离工具仍见Restricted；获准正常用户工具进程只读核对CurrentUser=RemoteSigned、EffectivePolicy=RemoteSigned。Agent没有设置/覆盖策略或换脚本入口，使用正常用户环境重跑同一隔离基线build.ps1。

构建退出0，产物`build/task13c2b/windows-baseline/dist/LanTrans-0.3.4.exe`，4249600字节，SHA256=`b4fa87031c75b4ac3ee98d02725f36c9aa568e55599f4372460197def3aff73d`，产品版本0.3.4。引擎来自同次固定851d8d9原生构建，`build/native/LanTrans.Engine.dll`为5193728字节，SHA256=`6c601221887bc0f76d261f6d8c074bd132d5f20fa273614c120548af1417dca2`，版本0.3.4；从EXE内嵌gzip解压后的引擎hash与该DLL相同。未采用CI包，不构造CI来源。

同基线tests/branding.ps1退出0：EXE/DLL版本一致、官方七帧图标及版权检查通过；build/bump-version.ps1 -Check退出0，未升版。构建日志windows-build-after-user-policy.log、windows-branding.log、windows-version-check.log、windows-material.json均在本机build/task13c2b忽略目录。没有重跑整套Windows网络基线或宣称实机互通通过。

启动前LanTrans无匹配进程且UDP/TCP2425无监听；通过已核验EXE正常Start-Process启动（工具要求使用Hidden），未运行旧任务12入口。随后核对恰好一个LanTrans且路径完全匹配，MainWindowTitle=LanTrans Ver. 0.3.4，Responding=true，有窗口句柄，该进程独占UDP/TCP2425监听。仅取进程/窗口元数据，没有读取窗口会话正文；未用CUA直接观察画面或权限提示，所以不把窗口可见/可操作及提示处理写成已验收。

最新结论：固定Windows材料及正确单实例/2425准备已完成，原脚本策略阻塞解除；现场窗口显示/权限与两端参与者当前状态仍待Mac协调端及用户确认。复用本次实例，不重复启动。正常启动可自动上线广播；没有点击发送，没有发送文字、文件、目录或图片，没有自行执行13C2C。下一步Mac协调端接收两端准备并确认剩余现场条件后另派13C2C。此回执不是发现/聊天通过证明。
