# Windows 与 macOS 开发环境

当前实机进度（2026-12-02）：13F3-D9已由用户反馈及双端原生完成记录交叉确认基本双向PASS（1874/1948bytes），Windows收尾已接收，严格源目标hash对照的待补边界保留。用户新增自动联系人要求，Mac已实现13E2B6启动即发现/点选接原聊天及文件，集中审阅与CI后下一轮先验此入口，再做13F剩余合成文件、目录、图片与取消恢复矩阵；详见[本轮结果](reviews/task-013f3-d9-device-results.md)和[下一测试卡](tasks/task-013f2-next-matrix.md)。下文早期准备状态及命令保留为阶段记录。

仓库：<https://github.com/Tinkerzyx/Lan_Trans>。两台电脑分别克隆同一个仓库，用提交和短分支交换代码。每次切换电脑先提交并推送，另一端再拉取；存在本地修改时先处理修改，不执行强制覆盖。Git 工作副本和 `.git` 不通过 360Sync、iCloud 等文件同步软件在两台机器之间同步。

## 本地验收、分支同步与最终一次CI（2026-12-03）

本节是用户最新协作规则，覆盖此前按子任务或带ci:full的PR逐提交全量CI的旧约定。GitHub用于保存、查看、审阅和融合代码；实机结果是功能可用的验收依据。

1. main保存已整批本地验收的正式源码；两端从同一确定base各建codex/分支。中间提交可随时推送备份、开PR、审阅另一端分支和完整SHA，不需要等待云端编译才能继续。
2. 每端在本机编译，运行与修改有关的定向检查，验证本端新增功能和跨端交互。记录源码完整SHA、实际运行文件hash、测试内容/结果及日志位置。修改后重测受影响项目；不把所有历史全量检查重复跑作每一小步的门槛。
3. 每轮交接仍在对应Issue/PR：任务号、对象、分支/完整SHA、实际包hash、PASS/FAIL/NOT_RUN、下一owner与动作。可直接fetch/show对方开发分支作实现决策，不把“未合main”当看不到或不能配合的理由。不通过新邮箱或其他repo任务中转。
4. 两端各自功能及交互通过后，提交到同一整合分支，形成一个汇总PR。按实际需要区分公共逻辑与平台实现，不为形式强行抽象。双方从整合分支本地编译并验证融合后的结果；通过后定稿，核完整head/合并差异，整批合入main。只在这次main push跑一次双端全量CI，核最终合并SHA。不要对同一批再做PR全量+main全量两遍，也不要逐个小PR合main触发一串全量构建。
5. 自动CI不再监听pull_request事件；创建/更新PR、打ci:full标签、推送开发分支均不触发全量job。保留main push和手动workflow_dispatch；手动只用于明确要求的最终或环境问题核验，不作为中间步骤默认动作。
6. 最终CI若发现环境差异或遗漏，回到开发分支定向修复、补本地验收，再整体提交；不得把失败标成通过。实机成功和跨平台构建结果分别记录，CI不代替实机，实机也不被写成CI已运行。

本地包与云端包都记录来源，不要求每轮交互只能用云端artifact。正式发行/升版/签名公证仍沿既有发布流程，main融合不自动等同发行。对流程/文档变更只做相应静态检查，不为其专门跑产品全量；本次切换可用skip-ci合并提交避免引导策略再耗一次双端构建。

## 当前范围

最新任务13路线（2026-12-01）：D1W/PR106已由Mac正式接收；D2A/PR108完整3cc30d96843dde7b8cfab2ee93cddd003eec74c0已由Windows正式接收，CI46696430886双端成功。D2B流状态、D2C不覆盖目录保存和D2D checked/CTR/UI接收已本地实现并通过定向真实回环（见handoff末节）；D3复用发送及D4实际Windows树流/原decoder交叉核验已本地完成；整个D将在PR110对最终SHA加ci:full集中双端CI和Windows审阅，范围与限制见[集中说明](reviews/task-013e2b5d-directory-milestone.md)。旧完整3e0df7ab..集中CI46714556013双端全部成功，但Windows集中审阅提出目录枚举预算/取消P2；现已本地修复并补宽目录/确定性枚举取消测试，最终修复SHA在同PR110集中复验/复审。整个D最终b76149b6e7c593fc86bd0f21850af1421b695ddc已获Windows正式接收，CI46720401491双端全部成功。当前E图片迁移在PR112集中收口：原图片模块/原界面已接入真实四格式收发及失败清理，最终修复2ae7981c097b6f8d34f9ea0022d49ca7640734e9已获Windows正式接收，CI46743417197 attempt2双端全部步骤成功，首次legacy偶发超时历史保留。当前进入[13F准备及操作卡](tasks/task-013f-device-acceptance.md)，先F1双方材料READY，再确认用户现场可配合。实体/B4F/12E2仍待完成，不称实体验收通过。

任务12A/B/C/D已接收；当前派发仅为 [任务12E定向复测](tasks/task-012e-json-gui-retest.md)，先确认参与者及同提交材料就绪，再按操作卡做一次合成JSON的GUI复测；不编译或安装依赖。当前剩余两个收口阶段见 [收口计划](task-012-closeout.md)。下面的环境与命令是工程参考，不是本轮需要执行的步骤。总体进度见 [承接摘要](task-012-resume.md)。

任务 10 图形聊天已接收，任务 11 单文件选择/保存/进度/取消的实现与自动基线有条件接收；实体 GUI 两机和 IME/权限现场仍待测。任务 12 已在 Mac 完成跨 offer 序号修正、图片消息/受限预览与本地检查，交 Windows 审阅；真实接收 JSON 闪退未解决，GUI 两机验收未通过。Windows GUI 测试构建/入口/样本已准备。通俗进度见 mac-status.md，开发执行见 macos-agent-task.md。

Windows 正式客户端仍为 WPF / .NET Framework 4.8 和现有 C++ 引擎，Win7 客户端保留。Mac 首个目标为 Apple Silicon arm64，首版产品功能是发现、聊天、文件/文件夹与图片互传，打印后续补齐。

当前 Mac 默认入口检查最小 C++ 工具链及 UTF-8 C ABI，添加 `--swift` 才执行 Swift/C++ 互调检查。它不包含通信引擎，不生成可聊天的 Mac 应用。最低 macOS 版本在 Mac 应用工程建立时根据实机和 SDK 确定；CI 使用 macOS 15 arm64 构建环境，不等于产品最低系统版本。

## Windows

安装 Visual Studio 2022 的 C++ 桌面开发、MSVC v143、Windows SDK 和 .NET Framework 4.8 开发组件，以及 64 位 Python 3.13。现有构建脚本需要 Windows PowerShell 5.1。

在仓库根目录使用 Windows PowerShell 执行：

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r tests/requirements.txt
powershell -NoProfile -File tools/check-windows.ps1 -Python .\.venv\Scripts\python.exe
```

以上示例沿用现有 PowerShell 执行策略；若环境不允许执行脚本，记录原始错误并交由环境管理员处理，不改变策略。本轮独立托管单测不在受限本机运行此完整客户端基线命令。

检查会完整构建 Windows 应用，验证 SDK 自动选择、十进制版本进位、EXE/DLL 版本与官方图标、内嵌资源、真实消息加解密/签名、启停、发现、文件夹与图片双向传输。测试使用临时端口及隔离目录，不替换已安装的客户端，也不发布更新。生产设备身份与测试固定身份分开编译。

各 Windows 构建入口共用 `build/windows-sdk.ps1`，只从完整的数字版本 SDK 中按版本选择，忽略 Windows Driver Kit 的 `wdf` 等目录。`tests/windows-sdk.ps1` 使用隔离目录验证选择规则。

该入口不包含 WPF 交互、Win7 实机、安装更新和打印机验收。相关独立测试保留在 `tests/`；CI 的成功不能替代这些验收。

单独构建仍用 `build.ps1`；`build/installer.ps1` 和发布脚本使用现有 Windows 发布账户的 DPAPI 私钥，属于独立发布流程。GitHub CI 不调用它们，不更换发布公钥或密钥。

## macOS

1. 先检查已有的 Apple 命令行编译工具和 macOS SDK；缺失时用 `xcode-select --install` 安装兼容的 Command Line Tools。当前 C++ 阶段不要求完整 Xcode。
2. `xcode-select --print-path` 可以指向独立 Command Line Tools，也可以指向已有 Xcode；以实际编译运行通过为准。保留已有可用配置。
3. 使用 GitHub Desktop 登录自己的 GitHub 账户并克隆仓库，或在终端执行以下命令。开发目录建议放在本机用户目录，不放入 iCloud 桌面/文稿或文件同步目录。

```bash
mkdir -p ~/Developer
cd ~/Developer
git clone https://github.com/Tinkerzyx/Lan_Trans.git
cd Lan_Trans
bash tools/check-macos.sh
```

默认检查只需要 Git、Apple Clang/链接器及 macOS SDK，不要求 Homebrew、CMake、Python 或 Swift。`bash tools/check-macos.sh --swift` 额外要求可用的 Swift 编译器和匹配 SDK。完整 Xcode 在需要其应用工程构建/调试工具时再配置。CMake、Python 和加密依赖在实际工程需要时再补齐。Mac Agent 的当前执行任务见 [最小构建任务](macos-agent-task.md)。若仓库为私有，先通过 GitHub Desktop 完成登录/克隆，不在终端输入 GitHub 账户密码。

Mac 端开发会话选择这个本地仓库根目录作为工作目录，先读取 `AGENTS.md` 和 `docs/handoff.md`。可以直接给开发会话以下任务：

> 这是 LanTrans 的 Apple Silicon Mac 开发副本。先读取 AGENTS.md、docs/development.md 和 docs/handoff.md，确认分支与提交，运行 bash tools/check-macos.sh。将系统、Xcode、架构、检查结果及失败日志记录到 build/ 下，并把结论更新到 docs/handoff.md。本轮先完成平台基线，不改现有 Windows 协议或引擎。

把 `git rev-parse --short HEAD`、检查结果和需要解决的报错带回当前开发会话即可。代码、协作约定和进度记录随仓库交换。

## 离线 IPDict 密码学检查

Mac 使用 `LANTRANS_CRYPTO_PYTHON=/path/to/development/python bash tools/check-macos-crypto.sh`，支持既有 sanitizer 参数。系统 Security/CommonCrypto 是唯一用户运行依赖；Python cryptography 只用于独立开发 oracle，CI 使用 Python 3.13 和 tests/requirements.txt。接口、计数进位、失败输出与公开 Mac 反向样本见 [密码学实现合同](ipdict-crypto.md)。

## 原生 Mac 聊天应用

任务 10 原生入口与交付合同见 [LanTrans.app](macos-app.md)。构建 `bash tools/build-macos-app.sh`，产物 `build/macos-app/LanTrans.app` / `LanTrans-macOS.zip`；用户运行不需终端或开发依赖。自动检查为 check-macos-app.sh，GUI 与 CLI 复用后台 C session 和相同密钥/信任，单文件已接入同一窗口；独立检查 check-macos-files.sh 和 C++/Swift 联动 sanitizer 入口 check-macos-file-sanitizers.sh，图片专用功能与受限系统预览已接入，独立检查 check-macos-images.sh；目录后续接续。

## CHAT DEV 文本入口

任务 7 的启动器为 `tools/Start-Mac-Chat-Test.command`，共享状态/系统密钥存储/UDP 接入与操作卡见 [Mac CHAT DEV](mac-chat-dev.md)。自动检查为 `LANTRANS_CRYPTO_PYTHON=/path/to/development/python bash tools/check-macos-chat.sh`，测试数据只使用自建临时目录，用户入口无需 Python。实体 Windows/Mac 聊天仍由派发端审阅后安排，不能把本机回环当成实体验收。

## CI 与发布

真实双机聊天的准备/操作见 `docs/tasks/task-008-real-chat.md`。Windows 新入口 `tools/Start-Windows-Chat-Test.cmd` 会显示正在运行客户端的公钥指纹，Mac 使用 `tools/Start-Mac-Chat-Test.command` 核对并确认后聊天。Windows 指纹工具的独立检查为 `python tests/local_key_fingerprint.py`，仅开发测试需 Python，用户双击入口不需 Python。此项不等于已经完成实体互通。

进度：任务 8 一次当前 LAN/两设备的用户辅助加密文本往返已接收，证据及边界见其文末；不是长期/换网/附件或正式产品验收。任务 9 的阶段/原因 schema、状态命令及受控恢复合同见 [聊天诊断](chat-diagnostics.md)，自动检查继续由 check-macos-chat.sh 运行，不需用户重搭环境或重复手动聊天。

共享协议实现可单独检查：Windows 使用 `powershell -NoProfile -File tools/check-portable.ps1`，Mac 使用 `bash tools/check-portable.sh`。Windows 入口以 MSVC `/W4 /WX` 编译 v1、IPDict 和真正的 C11 调用程序；Mac 入口支持已有 sanitizer 参数。二者均读取同一组固定参考样本。

IPDict 密码学参考使用 `powershell -NoProfile -File tests/export-crypto.ps1`，依赖已有 Windows 构建产物和 tests/requirements.txt。它调用实际 Windows 签名/封装/解封装方法并由独立 Python 双向验证，固定输入说明及 Mac 回传验收方式见 `tests/protocol/crypto-reference.md`；工具与公开合成测试密钥不进入正式客户端。

`.github/workflows/ci.yml` 仅在整批主线推送和明确手动触发时运行两个任务：Windows 2022 的现有应用构建/核心回归，以及 macOS 15 arm64 的工具链/跨语言检查。构建工具和测试输出位于被忽略的 `build/`；Windows 便携 EXE 可以从该次 Actions 的 artifact 下载，产物不进入 Git 源码历史。

GitHub Actions 检查的是各自运行环境，不能证明你的 Windows 与 Mac 在实际 Wi-Fi 中能互相发现。局域网广播、系统权限、睡眠唤醒及跨机传输要在两台实体电脑上验证。

`VERSION.txt` 是唯一产品版本源。环境、测试和文档搭建本身不升版。功能发布由发布负责人执行一次 `build/bump-version.ps1`，两端读取同一个版本；网络协议版本和本机 ABI 版本分别管理。Mac 对外分发的 Developer ID 签名、公证和自动更新在发布阶段接入。

## 迁移顺序与验收

| 阶段 | 工作 | 通过条件 |
| --- | --- | --- |
| 平台基线 | 源码入 Git、干净 Windows 构建、Mac 工具链与 C ABI 检查 | 两端使用同一提交，自动检查和 Mac 实机工具链检查通过 |
| 协议合同 | 从当前源码和测试提取网络字段、身份、加密、回执、目录流及图片标记规则 | 有共同协议文档、样本和可重复的行为测试 |
| 无界面共享引擎 | 逐模块提取/实现发现、加密消息、文件与图片互传，隔离系统依赖 | 新 Mac 引擎与现有 Windows 引擎在两台电脑上双向互通 |
| Mac 界面 | 原生联系人、会话、文件选择/拖放、图片、进度和历史 | 权限、中文输入、断网、重启、睡眠唤醒通过实机测试 |
| 逐步合流 | Windows 逐模块采用已验证的共享实现 | 现有 Windows 回归保持通过，两端共用协议实现逐步增加 |

现有 `core/` 并非纯跨平台库。新增共享代码可置于 `shared/engine/`，系统适配置于 `platform/windows/` 与 `platform/macos/`，Mac 界面置于 `macos/`；在对应工作开始时建立真实工程，不预先搬动现有源码。

## 共享协议模块初步检查

任务 5 的机器身份提供器及真实身份开发入口见 `docs/macos-identity.md`。Mac 独立检查为 `bash tools/check-macos-identity.sh`、`bash tools/check-identity-launcher.sh`；沿用 CLT，显式链接 IOKit/CoreFoundation，不安装加密库。固定 TEST 入口保留，两个用户入口共用启动流程。

任务 3 的发现状态机、v1/IPDict 发现语义与独立 Mac UDP 探针见 `docs/discovery.md`。共享检查已包含假时钟与 C11 发现调用测试；`bash tools/check-discovery.sh` 另行执行有界真实 UDP 回环，自动测试仅使用回环临时端口。

`docs/wire-protocol.md` 记录 v1 与 IPDict 两条现有路径及尚未覆盖的协议项。`bash tools/check-portable.sh` 编译共享 v1 帧解析器、IPDict 无加密基础编解码器，运行固定字节样本、边界测试和 C11 调用回环；需要 C++17 与 C11 编译器，可在 CLT 环境运行，不替代跨机互通验收。完整 Xcode 仅在实际应用工程或调试工具需要时配置。

## 13C2B最新派发

13C2A已接收，当前[Windows执行端准备](tasks/task-013c2b-windows-prepare.md)：核验固定材料、必要正常构建、正常EXE启动及唯一2425检查；不发送文字或文件。Mac准备已完成，双方就绪后另派13C2C。此为当前任务13入口，前述13C2A待审状态已经完成。

## 任务13最新推进至13D

13C2C发现步骤失败，F1已静态接收确认WPF身份过滤；13C3综合完成，当前[13D组合决策](tasks/task-013d-reuse-decision.md)。用户已确定原Mac内核为基础并接LanTrans原有界面，复用既有身份/信任/协议资产作必要适配。当前只审docs，不再继续未适配原版现场；接收后Mac执行13E1。前述13C2准备状态为历史阶段。

## 用户确定的Mac产品架构

Mac以原IPMessenger通信内核为基础，经必要适配接入LanTrans原有界面和体验，原版窗口不作为产品UI。当前PR#15/任务#14需按更新head审此路线的实施边界；旧“保留现通信引擎为主体”建议已被用户要求覆盖。接收后Mac实施13E1原内核抽离/桥接，再接LanTrans界面功能。

## 13E2B3B2C1 独占UDP监听事务（2026-11-30）

B3B2B精确CI46480131290已核实Windows/macOS双job success；PR39尚无正式review，不能称已验收。继续独立增量C1，将原测试桥内socket/bind抽为正式库内部CoreListener类别，保留原MessageCenter单udpSocket、原worker/pump及Stop屏障。先完成所有选项/非阻塞/CLOEXEC/bind/getsockname再发布fd；关闭reuse，端口冲突BUSY、不静默换端口，失败关闭局部fd且不关闭已准备的Store/runtime。pump/worker注册失败沿既有close终止句柄；Stop后的句柄不可重新启动。生产内部方法支持指定网络字节地址及主机字节端口，公开LT_ICStart仍关，不提供运行时身份或生产绑定覆盖。

测试构建loopback入口复用该正式库方法，新增端口占用失败后同句柄成功启动、重复启动BUSY/输出清零、第二socket不能占据活动端点，继续原发现/密钥/密文/回执/16KiB及Stop重绑定。补测选项和已停止runtime拒绝绑定。无生产Prepare、实际客户端或LAN广播；原92源/Windows/版本与三个既有tests/files修改保持。

下一C2：串行生产Start事务整合既有Prepare、明确运行状态/错误，启动回滚；C3：有界周期ENTRY/EXIT与presence/接收节流，最后B4原LanTrans UI。C1只是B3B2C子项，整体生产生命周期与真实Windows互通仍待完成。

## 13E2B3B2C2 生产启动状态与回滚（2026-11-30）

最新独立读取Issue38 Windows正式接收B3B2B完整1f530eb4b4cd31b3931f6bde3dca4d8de374408e、CI46480131290双端success。C1 PR41/Issue40尚无review，精确CI46485093283起初运行/排队；按独立增量继续C2，不称已合并或产品验收。

生产实验库公开Start现在必须先显式Prepare，直接复用C1独占0.0.0.0:2425监听事务、原MessageCenter接收worker及100ms pump，不调用仍被host门槛禁止的原legacy startup（不启动TCP/旧CryptoManager/旧Store）。不自动Prepare，不读第二身份Store，不在本轮运行真实生产入口。已准备过程仍进程单owner。无主动ENTRY/EXIT广播，C3及UI未接，本地running不代表在线、认证或送达。

新增24字节LT_ICState（generation偏移16）与LT_ICGetState，固定宽度/全输出清零/串行只读、无存储或网络副作用。NEW→PREPARED→STARTING→RUNNING；port仅RUNNING发布。重复Start BUSY且保留运行state；队列满在绑定前LIMIT，无新socket。端口冲突BUSY并发listener_bind_failed，回PREPARED保留Store/身份/目录，可原句柄重试。绑定后的pump/worker注册或异常失败由既有Stop屏障等所有work，再关闭fd/目录/Store，FAILED/last_start_error与transport_start_failed；不复活旧runtime，需新句柄。显式Stop清旧事件、发STOPPED，幂等且状态/代次稳定，关闭句柄禁止Start。原select接收线程要求fd<FD_SETSIZE，绑定事务在发布前拒高fd并关闭局部描述符。

测试archive公开Start默认仍阻止网络；新增仅测试编译的EnableStart只允许loopback/临时或指定测试端口，exhaust1/2分别真正填满64timer或16worker槽，再调用同公开Start，生产库没有这些测试API/字段。旧loopback测试入口也走同startTransport。测试不读生产MacIdentity/Store，不绑定2425或广播当前LAN。

新StartupTests覆盖：端口冲突后同句柄重试、运行快照/完整port、并发8线程重复Start+state、Stop屏障/代次/不可重启/释放端口；真实timer满导致pump失败、真实worker满导致pump已登记后worker失败，完整fail-closed、failed诊断、端口释放、新prepared owner在旧失败句柄Free之前可取得Store；队列满不绑定。C11校验新固定ABI；原真实UDP发现/key/显式确认/密文/重试/回执/16KiB基线保持。

下一Mac C3周期ENTRY/EXIT、presence/接收节流与完整B3B2C收口，再B4原LanTrans UI及有界实体互通。附件文件/目录/图片及12E2替换回归/13F仍待。B3B2C/B3/13E2整体未完成，C2不等于产品ready。原92源/Windows app core win7/版本/三个既有tests/files修改保持；未发行，不自动增版本。

## 13E2B3B2C3 周期发现、presence与接收节流（2026-11-30）

C2 d343568cb470624658bbc227e6406435d92cc19a实现范围已被Windows接收，CI46486267142双端success；C1源码通过但自身Mac CI仍待，整链未最终接收。当前C3复用共享Discovery的10秒ENTRY/45秒过期、源端点EXIT/NOTIFY/离开状态；生产原单socket周期公告、有序Stop屏障后尽力EXIT、独立未认证presence616字节及traffic24字节快照、200全局/160每IPv4/64来源表与诊断节流。信任/Store/Chat仍走既有明确确认路径。

完整实现/边界/测试见 `docs/reviews/task-013e2b3b2c3-presence.md`。实际 `bash tools/check-ipmsg-core.sh` 与 `bash tools/check-discovery.sh`退出0，日志分别`build/ipmsg-core/check-presence.log`/`discovery-c3.log`；原92源、生产符号、全部旧基线及新原socket上线/退出/快照/压力/恢复通过，只有loopback，无生产Store/实际LAN广播或客户端操作。新同SHA CI/Windows审阅待核，三个旧tests/files修改未纳入。下一Mac B4原LanTrans UI接新transport及明确确认控制，再另派有界实体双端发现文字；附件文件目录图片、12E2替换回归/13F仍待，不能称整条任务或产品验收完成。

依赖CI补核：C1 run46485093283随后completed/failure（Windows success、Mac cancelled）；已对原完整beeaf7b297b2443ecbc8ea36301dc011b98454c5执行`gh run rerun 46485093283 --failed`，新尝试queued，未最终通过。此前“仍排队”是旧状态，依赖链等待本精确重跑。

## 13E2B4A 原LanTrans UI接入候选（2026-11-30）

以C3完整879d7ca939f5921fbf010a4e8b1094d3b5defcd2为base，B4尚未整体完成。新增OriginalCoreTransport实现现有SessionClient，编译开关LANTRANS_ORIGINAL_CORE选择原核，原UI布局/品牌/图标/版本保持；既有默认产品构建暂不切换。候选脚本构建原库，完全不链接MacSession引擎，应用原进程单串行拥有句柄/定时drain，显式connect验证IPv4后Prepare/Start；关闭Free走原Stop/EXIT。订阅仅选择输入IPv4对应offer，票据/精确指纹经现有弹窗明确确认，拒绝则关闭；只把已确认所选peer的认证正文交现有消息界面。回调投主队列，UI代次与native事件代次分离，旧回调由现模型隔离。

B4A是接入骨架/候选，不是完整B4：新公开发送接口尚缺包号/请求关联，无法正确套现有“待发/送达/超时”卡片，因此新增SessionClient.supportsTextSend默认true、候选false，候选禁用发送并明确状态；默认旧实现和mock行为保持。文件功能不声明支持。下一B4B先补原核包号/peer关联SEND/DELIVERED/FAILED事件并测试，再接发送与联系人列表/在线呈现；之后才能切默认构建、派有界Windows GUI互通。C3快照此增量尚未显示完整联系人列表，不能称已完成。

实际验证：bash tools/build-macos-original-core-app.sh退出0（/tmp/lantrans-b4-build.log），生成build/macos-original-core-app/LanTrans.app，仅构建/ad-hoc签名，没有启动或调用生产Prepare/广播。原macOS源码/许可证一并打包。独立Swift UIAdapterSmoke编译运行退出0，验证初始化无网络/非法IPv4在Prepare前拒绝/发送门槛。新增tools/check-original-core-ui.sh并接CI。LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh：模型、现有Swift/C文字双向/重试/重连、C11检查PASS；随后FilePeerTests.py文件传输early EOF退出1，尚未定位，未宣称全通过，用户三个既有tests/files改动保留且未纳入。首次默认python缺cryptography后改用已有虚拟环境，无安装依赖或覆盖配置。git diff --check通过。Windows/原92源/版本不动，无发行。

下一Mac：B4B完成发送事件关联、presence联系人列表、候选回环集成/旧文件失败定位后再切换默认；Windows当前只代码审阅，Issue/PR双处携带完整SHA/base/范围/结果/CI反馈，不运行客户端。总任务文件目录图片/12E2/13F仍待，用户无需操作。

## 13E2B4B 发送关联与presence呈现（2026-11-30）

以B4A完整9908c7a7df856afec5371518dbe7afe0765c22a7为base继续，B4A Issue46未见Windows正式回执，不称已验收或合并。新增LT_ICSendTextTracked输出既有Chat包号，失败先清零；旧SendTextTo及wire格式保持。lane/目录串行复用同一Send，非另建队列/身份/Store。可选coreChatStatus回调带code/peer/packet，Facade用原V2诊断code、十进制包号text与完整peer span承载DELIVERED/FAILED；老测试host无新方法仍走旧报告。没有新增V2结构或网络字段。

候选Swift adapter启用supportsTextSend；明确确认后调用tracked，主线程先completion(request=packet)再发kind5“待发”卡片，draft按原模型成功队列回调清除；入队不是送达。drain仅接所选完整peer的chat_delivered/chat_timeout且能解析UInt32包号，映射原kind7/8，由现有模型更新同generation+packet卡片；失败保留草稿，超时沿旧模型恢复草稿。断开/重连代次过滤保持。接收仍仅发布认证正文。文件不声明支持。

每100ms最多512项presence快照，变化时一次事件到主队列，现有侧栏加“已发现设备（未认证）”名称与在线/离开/离线显示；只读呈现，不点击自动换对端、不自动信任。列表与Chat ready分离，断开清列表。默认旧产品构建保持，只有原核候选启用新实现。

验证：bash tools/check-ipmsg-core.sh退出0（/tmp/b4b-core.log），新增tracked返回packet与原socket实际加密/回执匹配和V2 peer长度断言，全部旧基线/C2/C3保持。首次把候选构建与核心检查同时启动导致同archive写入冲突，已改为串行重跑通过，不是代码失败。旧Swift ModelTests单独编译运行退出0，草稿/容量/旧代次隔离保持；候选构建和UIAdapterSmoke验证tracked能力/非法IP在Prepare前拒绝/未连接或旧generation发送返回5、request0，无生产身份或网络启动。完整旧应用文件early EOF问题沿B4A仍未定位，本轮未重跑整套，不把该失败写成通过。用户原三个tests/files修改保留，未纳入。

当前B4B仍为候选接入，不是产品换核或实体GUI互通证明。下一Mac B4C：候选Swift adapter到真实回环对端的端到端发送/回执/超时/重连测试、联系人与明确确认交互验证，定位旧文件检查失败，再决定默认构建切换。Windows审代码及同SHA CI，Issue/PR双处反馈；不启动客户端、不发文件，用户无需操作。附件授权/文件目录图片、12E2替换回归及13F仍待。

## 13E2B4C 原核Swift端到端与文件失败定位（2026-11-30）

以B4B完整9d3f3c7dc7f54d3c06a04bdd37c27a6d95f633db为base；未核正式验收，依赖PR未合并。新增LANTRANS_ORIGINAL_CORE_TEST分支仅在独立Swift测试二进制启用，使用既有test archive/CoreTesting的Prepare/loopback/公告目标；正式候选仍走真实Prepare/固定2425，不导入测试header/读取测试参数。无新增生产身份或端口override，未启动实际用户应用/读取生产Store或广播LAN。

OriginalCoreIntegration将真实ChatModel→OriginalCoreTransport→原Facade/MessageCenter单socket/runtime→独立Python密码学对端连通，测试两轮UTF8/LF发送/真实回执，首次不ACK等待同密文重发，独立对端重复正文只显示一次；断开重连同Store公钥保持，但已pin仍需新票据明确确认；旧trust offer不能拒绝新代次；第三条不回执，实际10秒超时恢复draft；presence上线及断开清空；最后另连明确拒绝不ready。测试只是无窗口模型/真实UDP loopback，不是截图UI或Windows实体互通。新增check-original-core-integration.sh并接同SHA CI。

文件失败已定位：临时/tmp/lantrans-b4c-clean-tests从git HEAD导出已提交FileIntegration.swift/FilePeerTests.py，复用当前Swift模型和既有test静态库编译file-clean-b4c，完整已提交文件基线退出0（/tmp/b4c-clean-files.log，20交替/大文件/错误授权/恢复等通过）。原工作区完整check-macos-files.sh复跑仍early EOF，首轮base64/0byte成功，第二轮repeat-1使用用户新增encoding=hex；当前MacFiles.cpp parseLegacyRequest明确要求suite0x41900004并base64解码，不支持0x40900004 hex，因此拒绝新fixture。属于新增测试要求暴露旧文件实现能力缺口，不是B4新transport回归；未改/丢弃/纳入用户三个tests/files改动，也未放宽认证校验。后续文件任务需复用已有codec补hex并保持负向向量，不能写整套工作区文件检查已通过。

下一Mac B4D：审阅依赖/精确CI收口，补候选实际窗口/联系人选择/有界实机执行准备，再决定默认构建切换；尚未将默认应用换核。文件目录图片/hex缺口、12E2替换回归、13F仍待。Windows本轮只审实现/测试证据与同SHA CI，Issue/PR双处反馈完整SHA/base/范围/结论/下一方，无需客户端操作。

## 13E2B4D 窗口离线验证与实机准备（2026-11-30）

在B4C完整3d023604dc08e9192e80eddaf4a8cfa9ff9164ec上继续，Issue50暂无Windows回执，CI46493060259最近Windows运行/Mac排队，不能称已验收。默认构建仍不换核。

候选侧栏现在同时显示发现名称、在线/离开/离线与IPv4；当前聊天卡片明确“已确认聊天身份”，不把发现在线当成认证。确认弹窗名称取同peer的presence显示名（没有则回退），仍绑定原票据/完整指纹；手工输入IPv4选择流程保持，发现列表只读，不自动换对端/自动信任。附件不可用提示改为本机功能正在接入，不误称对端能力不足。旧产品默认提示保持。

新增编译隔离LANTRANS_WINDOW_RENDER仅用于fixture渲染二进制，排除真正App入口，使用WindowFixture注入事件、从未实例化SessionTransport/调用生产Prepare或Start。链接production归档仅满足类型/默认参数，不能误写“未链接网络”。模型断言检查联系人状态、明确确认/消息送达及附件禁用；NSHostingView实际离屏渲染现ChatWindow为build/ipmsg-core/window.png（1040x720逻辑点），使用候选包官方icns，人工读取图像检查三状态/地址/消息卡片/草稿区/附件提示。此为真实SwiftUI布局离屏快照，不是运行中的用户窗口或原生弹窗点击测试；没有假称实机验收。新check-original-core-window.sh进入CI。

实机步骤见docs/tasks/task-013e2b4d-device-preparation.md：Windows本轮审查准备计划、回报版本/hash/指纹显示入口与端口冲突，不运行或发送。Mac下一须先核依赖/精确CI，再派独立编号执行任务，固定完整SHA和candidate二进制hash。未来按发现→整指纹核对→少量双向文字→一次断开重连/拒绝→退出端口释放顺序，有失败停在该步；不测附件，不用重启替代诊断。反馈本Issue/PR双处，不混其他repo任务。

下一B4E：依赖审阅/CI收口后，实际候选窗口交互及有界Windows双机执行；本轮只完成离线窗口/模型检查及计划，不启动生产应用/广播LAN/读生产Store。B4整体/默认替换仍未完成。文件hex缺口沿B4C诊断保留（工作区新增hex拒绝，已提交base64基线通过），用户三个tests/files改动未纳入。附件文件目录图片、12E2替换回归/13F仍待。

## 13E2B4E 审阅阻塞修复（2026-11-30）

已独立核B4C CI46493060259与B4D CI46494035145各自完整SHA双端success；读取Windows Issue50/52回执：新增范围静态通过但整链未接收，继承PR47/49 P1及PR45 P2。故本B4E改为优先修审阅阻塞，不派实际启动/发送；不因CI绿宣称依赖接收。C1原精确重跑46485093283已success，不再旧称排队。基于B4D211d93b24ecd9ba0099683e095cc84a5a3527f00实施。

P1：新增不可变TrustBinding完整peer/ticket/fingerprint/address/port，随kind3事件进入TrustOffer/弹窗标识，再由ChatModel.confirm原样传SessionClient.trust(offer)。旧默认transport/mock用协议默认适配保留generation旧API；原核adapter的generation-only trust明确不授权。io执行时检查显示binding与当前proposal全量相等及显示fingerprint一致，旧A动作遇B直接拒绝且不pin/不激活/不因旧拒绝关闭B；真正nativeConfirm只使用offer中不可变peer/ticket/fingerprint，不再读取可替换当前提议构造确认参数。TrustOffer.id包含generation/peer/ticket/fingerprint，主线程已收到B时旧A也无法通过模型校验。

确定性Swift原适配层回归：独立Python peer生成的真实公钥DER只在测试中传入；主线程显示真实A后，用io.sync+LT_ICOfferPeer创建同peer新端点B，及另一peer同IPv4的新B两种情况。测试专用holdDrain防定时poll改写fixture，B已安装并将事件排主队列，但主线程仍停留当前stack未交付B；点击A接受，再io.sync排在trust后检查B native snapshot known0/configured0。随后恢复主循环交付B、新B可明确拒绝/断开，再正常连接/双向文字/回执/超时回归。测试hook仅LANTRANS_ORIGINAL_CORE_TEST编译，正式归档/应用无该配置。不是仅mock或仅native接口回归，也不只是跨generation隔离。

P2：保留现代帧校验/已配置端点冲突与来源保护，将32条_discovered容量判断移至LT_DReceive/presence通知及Discovery动作之后，缓存满只拒绝新的key交换缓存/请求，不挡512联系人presence。测试时钟原目录routePacket填满32后第33可见online，40秒更新name/away/last_seen、45秒依旧在线；第33 GETPUBKEY不产生答复/offer或自动确认，证明未扩容key缓存，旧源EXIT/配置冲突/45秒规则保留。

加强B4C独立Python oracle：逐新包断言完整BODY等于两轮中文emoji/LF或timeout draft，同包重试继续回执但只发一次对应入站正文，不重复推进轮次。修正实机准备文档入口顺序：先输入IPv4点Connect明确启动监听，只观察发现保持未确认，再核整指纹和后续文字。Windows只读材料/已占端口及指纹脚本入口仍以Issue52回执为准，不重新启动或运行脚本。

下一执行方Mac在新SHA/精确CI及Windows增量复审接收后，才固定candidate二进制hash并派实际B4F执行卡；当前不派客户端运行。默认构建未切换，hex文件能力缺口/附件目录图片、12E2替换采用回归与13F仍待。用户三个tests/files改动保留未纳入，无生产身份Store读取/实际LAN广播。

## 13E2B4F 固定材料与执行交接（2026-11-30）

Windows已在Issue54/PR55正式接收完整4cd1ac4480da3808a0e26a7877b0f46b37335dd0的P1/P2修复；独立读取精确CI46548445947双端success。未修改运行时代码，基于该完整SHA构建候选并固定到build/task13b4f/同SHA/，不会被普通候选重建覆盖。原版本0.3.4/标题LanTrans Ver. 0.3.4保持，无发行增版/默认替换。

实际`bash tools/build-macos-original-core-app.sh`退出0（/tmp/b4f-build.log），`codesign --verify --deep --strict`退出0；nm核_LT_ICStart/_LT_ICConfirmPeer存在，_LT_MS/LT_ICTest/testReplaceEndpoint不存在。实际exe SHA256=6ebaa802ce90839dfdd42e0bebd7588ebc174207939a1ea717619257d97cda29；zip SHA256=e2ef4e68edc647693b4d7228cd6a14be57bc1e8025e6829051fd4603011c7867。完整manifest见docs/references/task-013e2b4f-materials.json。此docs提交SHA与runtime SHA分开，不要求重建同一候选。

只读lsof核旧IPMessenger PID46819占UDP/TCP2425，其路径为早先原版baseline；未退出/强退或启动新应用。Windows此前Issue52固定材料版本0.3.4、source851d8d98e5d4c2649497800d0f515796bd27570b，task13c2b/windows-baseline/dist EXE SHA256=b4fa87031c75b4ac3ee98d02725f36c9aa568e55599f4372460197def3aff73d，不能与根dist同版本不同hash混用；当前PID/IPv4/材料需执行前重核。

用户当前WindowsIPv4与两端可配合时间已异步询问，尚未收到，不将过去同网确认当作当前地址。B4F执行卡docs/tasks/task-013e2b4f-device-execution.md已写具体双方职责/当前READY回报/后续正常退出旧实例→Connect启动监听且仅发现→全指纹确认→各一条UTF8文字→一次重连拒绝→正常退出释放端口。发现或其他步骤失败停在该步，不循环重启/发送，不派附件任务。

当前完成的是材料固定和交接，不是实机执行或双机验收。Windows接收后先回报精确材料/当前地址/占用READY或阻塞；收到用户可配合信息后Mac协调执行。未运行生产Prepare/读取生产Store或广播LAN。三个用户tests/files修改未纳入，hex缺口/附件文件目录图片、12E2替换回归/13F仍待。git diff --check通过，docs-only无新增代码回归；不能以新文档CI代替runtime已通过的CI或实机观察。

## B4G 标准Mac开发包切换原内核（2026-11-30）

用户说明Windows已汇报并要求下一阶段。独立读取Issue56/PR57及总任务近期评论，尚未见新增Windows独立现场回执，保留B4F补证项；不否定用户现场双向文字通过，也不伪写已收齐Windows路径/hash/EXIT/指纹对比。下一阶段可独立推进构建路由，不重启实机。

标准`bash tools/build-macos-app.sh`或`production`现在委托已有原内核builder的default模式，产物仍build/macos-app/LanTrans.app及LanTrans-macOS.zip、bundle ID com.tinkerzyx.lantrans.dev、VERSION.txt和官方图标不变。复用同一原内核UI适配，未另造传输；不链接旧MacSession。显式candidate模式仍输出build/macos-original-core-app并保留独立bundle ID。

旧生产实现保留显式`bash tools/build-macos-app.sh legacy-production`，独立build/macos-legacy-app输出与com.tinkerzyx.lantrans.legacy.dev，防覆盖默认包；`test`入口和旧C ABI/附件回归库不变。PackageTests增加默认包原核Start/Tracked/Confirm符号、禁止LT_MS/测试API/竞态hook、正式bundleID与原mac源码材料断言。原图标/七帧来源/系统依赖/签名/ZIP可执行权限与中文空格路径验证保持。CI旧test模型验证仍用legacy测试库，最终production打包检查现在明确验证新原核包，不能把旧测试库误称新核附件已测。

已知功能边界：新默认开发包仅发现/明确指纹/文字，附件按钮继续禁用并显示正在接入；旧实现文件功能可用性仅由显式legacy构建保留，不声称新默认支持文件/目录/图片或hex。此为开发构建路由切换，不安装/覆盖用户应用、不发行、不合并，VERSION保持0.3.4。原已固定B4F实机材料不变。

实际`bash tools/build-macos-app.sh production`退出0（/tmp/b4g-default.log）；`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b4g-package.log）。`bash tools/build-macos-app.sh legacy-production`退出0（/tmp/b4g-legacy.log），额外nm核旧_MSCreate存在/无_ICStart/测试API，legacy bundle ID正确；两种包隔离。只构建未启动生产应用/身份Store/局域网。本轮不重跑未改网络/Swift全回归；用户三个tests/files修改保留未纳入，工作区额外hex仍是已知缺口，完整文件检查不能报通过。git diff --check通过。

下一Mac B5A复用已有MacFiles/FileGrant/FileWire与原监听/worker的适配，先梳理所有权、授权、取消和单端口规则并实现最小连接桥，再接普通文件/目录/图片；同时定位Windows B4F回执实际链接。Windows本轮只审构建入口/产物隔离及同SHA CI，不运行或发送。默认包切换不等于12E2替换全回归或13F验收完成。

## B5A 附件引擎宿主桥（2026-11-30）

基于B4G e05ed7562ef075a775d63b62a31a8a9d7fd190eb开始附件复用，不另写文件密码学或传输流。MacFiles原先直接借旧Worker事件/stop/generation/nextTransfer/options，现提取内部C++ Host契约、原Command搬到独立MacFileCommands.h，原类型/字段/语义不变。旧Worker通过独立MacFilesSession.cpp适配（所有旧构建入口加入该源），旧Engine构造函数保持兼容；独立Core只编译同MacFiles.cpp+既有FileWire，不链接旧Session网络循环/Worker实现。Engine可借Host或由legacy适配构造拥有Host；声明顺序保证runner先join、State/描述符/cryptor释放、最后ownedHost释放。借Host/keys必须活过Engine。

新增CoreFileHost内部宿主桥：不可变非零generation，原收包transfer号单调CAS分配/不回绕，原引擎仍负责grant/fileID/状态；不建立第二身份/Store/重试。metadata复制入128条/32KiB bounded queue，名称<=256/已完成<=总字节/状态与方向校验，超额fail-closed；cancel同步关准入，Engine析构join后才能销毁Host/密钥。这里只含文件元数据，不存路径或文件正文，不新增公开C ABI。旧Session适配继续原fileEvent/stop/nextTransfer和test-only loopback行为。

本阶段不启用附件：新Host尚未由Facade/目录/Providers拥有，尚未接同Store密钥/原TCP单监听/授权收包到Host事件；不是已可发送文件。现MacFiles仍有自己的listener，不能直接为每peer实例化以争用2425，下一B5B需明确共享listener与原worker所有权、借用同Store/已确认peerkey，原回调生命周期与UDP目的地预算。Capabilities与UI附件按钮保持关闭，hex能力缺口未动。

实际测试：bash tools/check-ipmsg-core.sh退出0（/tmp/b5a-core.log），全部旧核心/原socket回环保持，新FileHostTests用真实原文件runner+CoreFileHost、supported=false验证在磁盘/网络前明确失败、metadata代次/复制/128准入、cancel拒late事件、Engine析构join以及未start时65命令容量fail-closed。CAS小修后独立重编运行FileHostTests退出0。链接检查无legacy Worker/MS依赖。原92源/窗口测试符号门槛保持。

bash tools/build-macos-app.sh test退出0（/tmp/b5a-legacy.log）。用此前从Git已提交版本导出的/tmp/lantrans-b4c-clean-tests/tests/files/FileIntegration.swift/FilePeerTests.py对新legacy归档编译运行（/tmp/b5a-files.log）退出0：20交替/17字节至64MiB双向、错误授权/FI/签名/身份/重放/offset拒绝、.part清理/不覆盖、取消/重连/恢复。没有覆盖用户三个未提交tests/files改动，不能写工作区额外hex测试通过。旧file sanitizer/CLI/session生命周期构建列表同步接适配源，但本轮未执行完整sanitizer/CLI长回归，交精确CI对应检查。git diff --check通过。

下一Mac B5B原单TCP监听/worker与provider-owned key上下文接线，再B5C明确授权取消/普通文件UI、目录图片；Windows本轮代码审阅新Host/析构顺序/legacy兼容/预算及同SHA CI，Issue/PR双处反馈，不需客户端操作或发送。默认新核仍仅发现/文字，未发行，版本/Windows/上游原92源不动；B4F独立Windows补证、hex/12E2/13F继续保留。

## B5B1 原TCP监听与附件密钥上下文（2026-11-30）

以B5A9dcfcaba9da02fdafe40bcd24bd7295aade8cfe6为base，Issue61未见review；随后独立核PR62精确双端CI成功，不当正式接收。当前实现B5B第一增量，完整Facade/目录附件路由仍待B5B2。

CoreListener类别新增TCP事务：局部fd/非阻塞/CLOEXEC/SO_NOSIGPIPE，原MessageCenter.tcpSocket单owner，不开reuse、无fallback端口，bind/listen/getsockname成功才发布；冲突BUSY/输出0且可重试，重复绑定BUSY，原shutdownServer runtime屏障后关fd。fd限FD_SETSIZE以匹配文件引擎select。

同MacFiles新增借用listener构造参数，验证非阻塞stream且fd范围，不新开监听；文件Engine/runner只accept及拥有连接fd，不close借来listener。legacy构造默认仍自持监听，ownedlistener在nonblock失败时关闭以免构造异常泄漏。所有转select的文件连接nonblock前检查FD_SETSIZE，失败沿既有关闭路径。明确要求借listener独占给此Engine且活过Engine，不允许原TCP worker和文件runner同时accept。

CoreFileContext内部C接口新增provider file key租约：规范LT3/publicDER，拒未知/self/变钥，必须已由明确确认路径pin；单provider仅一附件上下文，第二次BUSY/输出null。不自动pin、不导出私钥、不建第二Store。peer key由上下文拥有，ownKey仅借同Store指针；调用者必须先cancel/join Engine，再free context，最后provider。创建/free需沿provider外部串行契约；尚未接Facade，因此不改变实际Prepare/Start/Stop行为或公开客户端API。getter只给内部crypto handle，不给私钥字节。

FileListenerTests实际test provider同Store/key检查、未知peer拒绝→fixture显式确认→file context、相同own公钥/peerDER、第二context拒绝和释放后可重取；原TCP临时loopback占用失败/同对象重试/重复绑定/选项，实际既有文件runner借原fd且无授权offer时拒连接不发数据，cancel/析构join后借fd仍有效，free密钥后原shutdown关闭fd/新连接拒绝。没有将TCP TIME_WAIT误当立即可重新bind；以fd失效/不再接受连接验证释放。首次SO_ACCEPTCONN校验在本机getsockopt失败导致测试异常，已改用可用SO_TYPE/非阻塞/fd校验并由原bind/listen事务保证监听，失败已解决。

初次完整core失败已解决；最终全core检查见追加验证。legacy test app构建通过（/tmp/b5b-legacy.log）。未修改的干净FileIntegration对新legacy归档运行出现line29 precondition失败，next inbound card已入数组导致last.completed不等本次outgoing size；与新hex需求是不同测试竞态。临时/tmp/B5BFileIntegration.swift仅将该断言按outgoing文件名匹配，独立Python完整既有文件基线通过（/tmp/b5b-files-diagnostic.log，20交替/双向大文件/拒错误授权/取消/重连）。这只是诊断对照，不称未修改全基线成功，不覆盖/纳入用户三项tests/files改动；工作区hex缺口保留。下一测试修复需单独最小hunk与用户已有fixture兼容。

当前不启用附件能力/按钮：原MessageCenter TCP帮手、provider租约和借fd引擎已测试，但Facade尚未拥有context/host/runner，未接已确认目录的offer/命令到文件事件/UDP预算。B5B2需实际收包路由和Stop统一归属后，才能B5C授权取消/普通文件UI，再目录图片。没有实机发送/生产Store/2425测试，原92源/Windows/版本保持。Windows本轮审代码/所有权与结果边界、同SHA CI，Issue/PR双处回执；用户无需操作。

## B5B2 原核附件路由与停止归属（2026-11-30）

在B5B1完整63994630d1f34c09cc17b207efa40235c0443e8f基础继续；本轮末Issue61/63暂无正式review，不称已验收。新增CoreFileLane由目录串行拥有，借同provider已明确pin的fileKeys、CoreFileHost及既有MacFiles Engine，唯一peer/唯一context/原TCP借fd；不使用旧Session网络循环。暂仅test archive可调用EnableFiles/FileCommand以验证，正式公共Start/Swift UI不激活附件、不修改chat-only能力声明。

目录enable前确认Chat lane存在/固定peer端点，预留64包预算再建单文件lane。真实原收包先匹配已配置来源端点及filePeer，IP2由既有文件引擎检查FILE并按既有签名/UID/重放规则处理，非附件仍回Chat；无配置peer不能启用。operation1/2/3/4映射旧Offer/Save/Cancel/Reject，显式path长度<=4096/NUL拒绝、transfer非零；outgoing只用低63位，incoming保存/拒绝保留高位64位ID，不能截断。命令复制后入原64条/1MiB文件runner队列，无同步磁盘/网络调用到coreQueue。

文件UDP不再从新Host直接sendto：新增Host.sendDatagram，legacy适配保持原fd直发，新CoreHost复制到64包/1MiB bounded queue并保留原10秒待发期；目录为这固定最大队列预留预算（enable时保守room64），与control/Chat共享128包/4MiB限制，文件worker不反向等目录。原MessageCenter pump在file/control/Chat间轮询、同socket发送，EAGAIN保留原wire租约/过期丢弃、系统send不是送达。复用原文件引擎offer重发/ACK，不新造重试协议。

文件host metadata队列在目录tick最多取128条，经可选coreFileEvent传不可变字典→固定Subscription异步准入→Facade V2 kind7/code=file_event/text=本地JSON/peer68字节。generation/transfer/total/completed为十进制字符串保留uint64，state/direction/attribute/error为整数，name为UTF8，不含路径/正文/密钥。此JSON是本地UI事件，不是wire字段；V1/V2结构尺寸不变。测试初次误用NSString unsignedLongLongValue导致异常，已改C++stoull完整64位转换并通过。Swift UI尚不消费kind7，附件按钮仍关闭，下一阶段再公开正式命令与UI。

Facade关闭顺序实际调整为关回调准入/推进代次→runtime stopAndWait（原UDP worker/pump停止）→directory.stopFiles取消/join真实文件runner、释放fileKeys→尽力EXIT→原shutdown关UDP/TCP→目录Chat/Store释放。Engine不再能在fd/key释放后运行；晚旧subscription被既有代次拒绝。File lane单独fail时停止并清队列/租约在后续验证丢弃，原TCP listener由Facade最终Stop释放，不为失败lane重开上下文。生产激活暂未开放。

实际 `bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b2-core-verified.log），扩充DiscoveryPumpTests：原Facade未确认enable拒绝并回滚TCP、确认后唯一文件lane/第二次BUSY、明确选择临时fixture→metadata64位ID77→原UDP泵实际加密offer由独立peer key打开验证FILE、原Cancel回传state6；独立peer构造既有SealFile入站offer经真实原UDP→file路由→state2保留高位transfer、实际ACK、明确Reject回传state8；活动offer下Stop/join。追加TCP释放断言后独立重编运行DiscoveryPumpTests退出0（/tmp/b5b2-facade-final.log），Stop后原UDP和TCP端口可重新绑定。新CoreFileHost测试确认UDP复制/64队列溢出fail-closed；全旧Chat/发现/监听/providers/回调预算保持，原92源/nm测试隔离保持。

legacy test app构建退出0（/tmp/b5b2-legacy.log）；基于上一阶段临时按文件名匹配进度的诊断副本，首次运行在初始canOfferFile断言失败，未得确切原因，不隐瞒或称其通过。增加READY-FILE诊断、未改产品源码再次编译运行独立Python完整既有文件基线退出0（/tmp/b5b2-files-diagnostic2.log，20交替/大文件/错授权/取消重连），初次准备态失败单列待追踪，不以重跑掩盖。未修改/纳入用户三个tests/files改动，hex缺口仍在；未重跑未修改的完整工作区文件用例，不宣称全通过。

`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5b2-default.log、/tmp/b5b2-package.log），默认新核正式包无LT_MS/测试符号，只有本地构建/回环fixture，无用户应用/实际Store/LAN/文件发送。git diff --check通过，版本/Windows/上游原92源保持。

本增量已可交Windows审核：B5C之前不开放附件。下一Mac B5C公开有代次/peer绑定的文件控制及Swift卡片/授权保存取消，完成真实文件字节回环和hex支持，再目录图片/12E2/13F；对首次legacy准备态失败与既有last卡片竞态保留跟踪。Windows本轮只审所有权/预算/本地事件合同/测试边界及同SHA CI，Issue/PR双处回执，不需实机操作。

## B5B2R1 取消撤销待发邀请P2（2026-11-30）

用户告知PR66审阅/四份CI成功，独立读完整f7b38215fb995066cd9fef48b21898e9fd3c3d38的review和CI：双端CI46573942360确success，但Windows明确暂不接收，需修取消完成后Host排队/目录EAGAIN lease仍可发旧邀请。故先回修，不进入B5C公开附件。

复用原Engine生命周期：Host新增sendOfferDatagram默认回落原sendDatagram，legacy适配网络行为不变；仅offer及重试发送附本地transfer/offer参数，不改变加密wire。CoreFileHost在outgoing state1分配不可回绕offer epoch并记录transfer；首个offer绑定原packet号，所有队列邀请带transfer/offer/epoch。授权开始state3或同transfer任一终态立即失效并清Host队列中的旧邀请；其他请求的busy/error不撤销当前邀请。ACK/control使用epoch0独立通道，不被普通取消/终态误删。

CoreFileLane取包和目录validWire都按活跃token复核，字段随原lease传递，已借出的EAGAIN包不会因lane仍存在而继续有效。新增router.sendOutbound在真正非阻塞rawsend前再次核lease；文件包通过Host同一mutex保护校验和rawsend，terminal fileEvent也取此mutex，因此不会发生“校验后取消已回state6、随后才send”的窄窗口。生产回调只有有界MSG_DONTWAIT rawsend，不反调目录/coreQueue，顺序actor→Host，文件worker不持锁等actor；Stop仍先等pump/runtime后cancel/join文件线程。原MessageCenter派生patch仅改这次发送门槛及后续hunk新行号，无修改原92源。普通取消不关闭整个文件lane；新transfer/即使重复caller ID的新epoch也不能复活旧lease。

确定性回归DiscoveryPumpTests：原FakeSend seam借TCP+已pin context+真实文件runner，EAGAIN实际持文件邀请lease，发Cancel并轮询到state6，解除背压后assert rawsend调用数不增/旧lease无包；另新offer未lease先Cancel，同样等待state6后pump无包；再新transfer可正常邀请，未关闭lane。FileHostTests逐state3/4/5/6/7/8检查Host排队及held lease失效、ACK保留、无关ID busy错误不误撤、重复ID新epoch不复活旧lease；并发sendCurrent callback被测试门闩暂停时terminal事件不能返回，释放send后才发布终态，证明最终发送屏障。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/cancel-core-final.log），含上述新增用例及全部旧核心/原socket/附件路由/停止/预算，原92源和production无测试符号保持；首次fixture字符串误当NSString的编译错误已改NSData显式字节长度后通过。`bash tools/build-macos-app.sh test`退出0（/tmp/cancel-legacy.log）；本轮未重跑有已知准备态/last卡片断言与hex缺口的完整文件工作区基线，不报其全绿。正式包结果见追加。git diff --check通过。

下一Windows对R1新完整SHA/精确CI复审P2，Issue/PR双处反馈；仅代码，不需运行客户端或传文件。接收后Mac才进入B5C公开generation/peer绑定控制/Swift授权保存取消及真实字节流，再hex/目录图片/12E2/13F。用户三个tests/files未提交改动未纳入，版本/Windows/上游原92源不动，无实际LAN或生产Store/用户文件操作。

## B5C1 公共文件控制与原Facade TCP字节流（2026-11-30）

已独立核PR68完整dc45f7972a9f64e3e69e650daa50a5eba119152d：Windows接收P2回修/B5B2静态路由范围，精确CI46580156435双端及全部步骤success。不把旧PR66拒收重写为通过，也不当新字节流验收。进入B5C第一增量。

新增LT_ICFilesEnable与LT_ICFileCommand，全部coreQueue串行，显式native handle generation（LT_ICGetState）+完整68字节peer；运行态/代次/已启用filePeer不符NOT_READY且输出0。Enable复用已审单TCP/已配置peer与同Store key租约，失败回滚TCP不伤UDP/chat；只准备本地handler，不广播文件能力/不表示对端已协商。test archive强制loopback，正式固定已绑定UDP端口/ANY，无生产端口身份覆盖。私有test enable改用同helper，旧回归保持。

op1普通文件offer输入transfer必须0，Facade原核分配不复用低63位ID；op2保存/op3取消/op4拒绝输入非零transfer，输出保留包括incoming高位的uint64。path仅1/2使用，显式UTF8长度<=4096、无NUL；2/4绑定已发布当前incoming state2，错误transfer/终态拒绝；metadata缓存先更新再发布UI事件。目录/Engine仍复制命令异步执行，OK只是排队；文件访问/不覆盖/临时文件/授权保持原引擎，不在coreQueue做磁盘I/O。caller必须同时遵守handle生命周期和UI代次隔离，native generation不是UI generation。B5C2才接UI调用。

DiscoveryPumpTests扩展实际TCP路径：publicEnable拒旧generation；已确认peer启用；原Facade选择临时fixture，经原UDP pump出加密FILE；测试peer解析原offer/fileID、用独立peer key封装已有modern文件请求，连接原TCP监听，真实授权后读完整密文并用既有CTR工具解密，逐字节匹配18字节fixture，Facade回state4/completed18。测试使用独立身份/key但复用本项目crypto/codec，不是独立Python密码学oracle。保留原源端点/pin/重放/取消P2回归；Stop后验证TCP不再接受连接，而非TIME_WAIT期间立即可重绑端口。未测新Facade正向保存字节流、覆盖/目录/图片/hex，这些仍待。

公共API回归：旧代次/wrong peer offer输出清零、原核分配ID/缺失源异步state7空名、incoming高位ID state2，错误ID拒绝不影响当前offer，正确公开Reject保持64位ID并回state8。文件lane以发布状态缓存拒绝过期transfer/非pending保存或拒绝，普通取消不关闭lane。真实TCP完成测试首次fixture名含17但实际18，错误固定长度断言已改按actual fixture.size校验后最终全核心通过，非产品流失败。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5c1-core-final.log），包含新实际TCP stream/公共绑定校验/所有旧回归和原92源/production测试隔离。正式包检查增加FilesEnable/FileCommand符号断言，结果见追加。未改legacy引擎/worker，本轮未重跑存在已知准备态/last-card/hex边界的完整legacy文件工作区；用户三个tests/files改动未纳入。git diff --check通过。无用户应用/生产身份Store/当前LAN或用户文件操作，只有test archive/loopback/临时fixture。

当前不是完整B5C：Swift仍不调用FilesEnable/Command，不消费file_event为卡片，不声明文件能力，附件按钮关闭。下一B5C2接远端能力/本机listener状态协商、不可变代次peer/transfer绑定的Swift保存授权与取消、入站真实字节流/hex及TCP重连/TIME_WAIT恢复验证，之后目录图片/12E2/13F。Windows本轮只审公共C合同/生命周期/实际测试证据和同SHA CI，Issue/PR双处回执，不需实机操作。

## B5C2A 公开文件成功流与 TCP 立即重绑（2026-11-30）

上一步 B5C1 的完整提交 d3a77dfe415de2c53eee6f50bf4b3387849e7d39 已获 Windows 在 PR70 正式接收；精确 CI46595187895 双端 success。本增量仅补其指出的公开 API 成功路径/落盘/重绑证据，不称完整 B5C2。

DiscoveryPumpTests 的成功出站改用公开 LT_ICFileCommand Offer，native 分配 ID 与事件一致；原 Facade/UDP/原 TCP 实际送出并逐字节验证18字节。新增签名入站 offer，经公开 Save 指定测试临时目标前确认目标不存在；测试 peer 接收真实 TCP 请求、认证并解析参数，回传17字节密文，Mac 到 state5 后落盘内容逐字节一致。再发不同 packet 的合法 offer，Save 到既有目标必须 state7/error4，内容不变且无遗留 .part。高位 incoming ID 保持完整。

原 TCP 帮手加入 SO_REUSEADDR，处理完成连接后 TIME_WAIT 的重绑；未加 SO_REUSEPORT，UDP 不变。实际成功文件流后 Stop，再用同一原帮手立即 bind 原 TCP 端口；FileListenerTests 另测关闭借监听 runner 后立即重绑，并用第二 owner 同端点竞争必须 BUSY/输出0。并不改变 wire、加密或现有授权规则。

验证命令与结果：
- `bash tools/check-ipmsg-core.sh`：初轮退出0，最终补充“成功流后原帮手立即重绑”断言后的全套结果见本节追加。
- `bash tools/build-macos-app.sh production`：退出0，/tmp/b5c2a-default.log。
- `python3 tests/session/PackageTests.py "$PWD"`：退出0，/tmp/b5c2a-package.log。
- `git diff --check`：提交前检查。

仅 loopback、测试身份和临时文件。peer 用独立密钥但复用项目 crypto/codec，不是独立 Python 密码学 oracle；不是 Windows 实机文件互通。没有启动用户应用、读生产 Store 或向当前局域网发文件。原92源、Windows与 VERSION0.3.4 保持；用户已有三个 tests/files 改动不纳入。既有 legacy 准备态/last-card/hex 缺口仍保留，本轮未重跑完整 legacy 文件工作区，不称全通过。

下一 Windows：只审本增量公开成功流、保存防覆盖、SO_REUSEADDR/单 owner 及精确 SHA 的双端 CI；无需运行客户端/传文件。在本 Issue 与对应 PR 双处回执。接收后下一 owner=macOS，B5C2B：Swift 不可变 UI/native generation、peer、transfer 绑定的附件卡片/明确保存授权/取消，远端能力与本机 listener 就绪；hex、目录/图片、12E2 替换回归、13F 最终验收随后。当前附件按钮仍关闭、不广播文件能力。未合并、关闭或发行。

最终 `bash tools/check-ipmsg-core.sh` 退出0（/tmp/b5c2a-core-final.log），包含成功流后原帮手立即重绑与所有旧核心回归、原92源校验/生产测试符号隔离。`git diff --check` 退出0。正式构建与打包检查对应同一产品源码；最后只追加测试断言和交接文档。

## B5C2B1 原核文件元数据到既有卡片（2026-11-30）

已核 Issue71/PR72 Windows正式接收完整710cc13fda393503beec5e8cc59a9d51e105a8e4；精确CI46600567930双端/所有步骤success。下一B5C2B拆分为可审增量，本次先交事件/卡片身份合同，不称完整附件UI或文件动作接通。

SessionEvent/FileCard增加不可变FileBinding（UI generation、native generation、完整peer、transfer），沿用现有卡片布局和有界100条集合。OriginalCoreTransport识别仅ready且选定peer的file_event，验证当前native运行态/代次，解析本地JSON后转既有kind11；元数据损坏则结束会话，不继续显示不确定卡片。JSON只是本地事件，不是wire。64位字段仅接受数字字符串并直接UInt64转换，不经Double；拒溢出/符号/指数/零ID，限制32KiB、名称4096UTF8字节/无NUL、state1..8、direction0..1（R1修正；原提交误写为1..2）及完成量<=total。

ChatModel只接收当前contact匹配的绑定；已有卡片若native generation/peer/transfer/UI generation绑定不同（包括变回unbound），拒绝更新。legacy事件仍使用nil绑定，原legacy接口与行为保持。正式adapter尚不调用FilesEnable/FileCommand，不协商远端文件能力，附件按钮保持关闭。下一B5C2B2才接不可变动作、明确保存/取消和能力/listener就绪；本轮没有把generation-only旧命令当新核授权入口。

测试在OriginalCoreIntegration增加离线合成metadata/card断言：UInt64.max、超过Double精度的total9007199254740993、中文/emoji保持，错误类型/溢出/格式/大小/旧native/peer/跨代次拒绝，以及同ID不同绑定不能改卡片、正确终态可更新。原独立Python对端继续真实Chat信任替换竞态/重试回执/重连/超时检查；新增文件卡片证据是合成事件，不声称真实native file_event到UI端到端、GUI点击或Windows实机文件互通。初次新增测试变量stale与既有信任fixture重名编译失败，已改名；最终结果见追加。

只用test身份、loopback与临时fixture，未启动用户客户端/生产Store/当前LAN。原92源/Windows/版本0.3.4不变，用户三个tests/files改动未纳入。legacy完整文件基线已有准备态/last-card/hex缺口保留，不以本轮模型检查替代。

下一Windows只审事件映射/64位解析、卡片绑定与legacy兼容、精确CI；在本Issue/PR双处回执，无需启动客户端/传文件。接收后owner=macOS继续B5C2B2，再hex/目录图片、12E2、13F；B4F独立Windows现场补证边界保留，不合并/关闭/发行。

实际命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 最终退出0（/tmp/b5c2b1-integration-final.log）；`bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 均退出0（对应 /tmp/b5c2b1-default.log、window.log、package.log）；`git diff --check`通过。窗口是离线NSHostingView渲染，未运行网络transport，不是实机点击证据。

`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh` 退出1（/tmp/b5c2b1-legacy-model.log）：前段Swift ModelTests、实际legacy聊天/重连和C11均PASS；随后已有用户修改的FilePeerTests在repeat-1的hex出站request读取报early EOF。保留已有hex支持缺口与失败，不删fixture、不纳入用户三项修改，也不称综合检查全通过。此轮只改Swift/本地事件，没有改legacy文件引擎或网络格式。

## B5C2B1R1 真实原核方向合同修正（2026-12-01）

Windows在Issue73/PR74审阅8380ef76bdbfb441e4c5a1aab456b0d40258c216发现P2并暂不接收：原MacFiles::State::event是receiving?0:1，CoreFileLane原样序列化，Swift误收1..2会把合法入站当坏metadata结束会话。精确CI46603091142虽双端成功，但原合成fixture同样写错，不是合同正确证据。本轮先回修，不进入B5C2B2。

解码器按既有native合同仅接受0=incoming、1=outgoing，保留UI outgoing=(direction==1)，不更改引擎枚举/wire/ABI。合成fixture改入站0，非法2；保留精确64位/peer/代次/绑定及错误输入覆盖。

新增同源跨语言回归：仅测试二进制DiscoveryPumpTests的fileEvent读取函数可把真实Facade V2 file_event JSON原文追加到测试输出。check-original-core-integration.sh先清空输出并运行完整check-ipmsg-core.sh，实际公共Offer/Save TCP测试产生JSON；再传路径给Swift集成测试，原文直接过生产OriginalFileMetadata.event及ChatModel。断言实际incoming0的pending/state2→progress/state3→saved/state5同完整绑定/17字节，实际outgoing1生成outgoing卡片。不是用decoder自身手写值产生“同源fixture”；新生成原文来自CoreFileLane/Facade的真实引擎事件。环境变量仅测试源使用，不是生产身份/能力覆盖；输出只在build下，未新增受版本控制build文件。

证据范围：原核实际loopback文件测试与Swift卡片边界在同一检查链内，以JSON回放连接；不是在线adapter文件事件泵到窗口的实时端到端，也不是GUI/Windows实机文件验收。附件按钮仍关闭，尚无FilesEnable/Command UI调用/能力协商；合成图和真实边界分开。原92源/Windows/版本0.3.4不变，用户三个tests/files改动保留。已有hex/legacy综合early EOF失败未修、不报全绿。

下一Windows复审R1新完整SHA及精确CI，反馈同时放本Issue/对应PR。仅审代码/CI，无需启动客户端或发文件；接收后Mac才继续B5C2B2明确动作/保存取消/能力/listener就绪，再hex/目录图片/12E2/13F，不合并/关闭/发行。实际最终命令结果见追加。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b1r1-integration.log），内部完整check-ipmsg-core.sh和实际Offer/Save TCP→原JSON输出、Swift回放边界、原独立Python聊天全通过。`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b1r1-default.log、/tmp/b5c2b1r1-package.log）；`git diff --check`通过。本轮未重跑已知hex失败的legacy综合文件用例，失败边界保持。

## B5C2B1R2 云端执行预算收口（2026-12-01）

Windows已核R1完整4fe4e9409eabb2b658c04a7e724c22b88686476f的方向P2及真实JSON→Swift/model回归修复正确、无新增源码阻塞，但Issue75/PR76整体暂不接收，需精确最终SHA双端完整CI。直接读取check-run142505607579 annotations确认“The job has exceeded the maximum execution time of 10m0s”；此前“取消原因未确证”现已查明为执行超时，arm64容量排队notice不能替代此原因。原样重跑的attempt2在本轮开始时仍进行中，不把重跑请求当收口。

本增量只将ci.yml macOS job timeout-minutes从10调整20，Windows25不变，步骤/覆盖/源码/测试/依赖均不变。当前完整基线包含多次原核构建及R1新增第二次完整core运行，以保证每次新鲜真实metadata；选用足够有界预算保留这些检查，避免为了提速依赖旧产物或删覆盖。20分钟为上限，不是期望耗时；后续可独立优化重复构建，但不在本CI收口夹带测试链改写。

本地只核配置差异及git diff --check，不重跑未变产品代码；R1本地全核心/真实JSON边界/原核聊天/正式包成功证据保持。实际结果由新完整SHA的云端双端CI判定，运行中/取消/单平台成功均不称全通过。用户三个tests/files改动不纳入，原92源/Windows/版本0.3.4不变。既有本地hex综合early EOF失败边界仍保留。

下一Windows审本预算差异、新精确SHA及完整双端CI，在本Issue与对应PR双处回执；须结合PR76已核源码范围，不把父PR的10分钟取消当成功。仅代码/CI，无需启动客户端或发文件。接收后Mac继续B5C2B2动作/保存取消/能力/listener就绪；附件按钮仍关闭，hex/目录图片/12E2/13F与B4F补证待后续。不合并、关闭或发行。

## B5C2B2A 不可变卡片动作与公开取消（2026-12-01）

已独立核Issue77/PR78：Windows正式接收442eec369de24d0851f76b7f9b618f3e95f7867c，精确CI46611819190双端success。R1方向P2及R2预算收口，继续B5C2B2首个可审增量；旧PR74拒收/10分钟超时历史保留。

SessionClient增加显式FileBinding动作方法，默认拒绝、绝不降级到旧generation-only接口。OriginalCoreTransport在串行io上缓存最近100条原核文件metadata（先更新缓存再emit），命令只接受当前ready/handle、UI代次、native运行态代次、选定完整peer、同transfer缓存绑定，以及有效活动状态。Save/Reject只能入站direction0/state2，Cancel限state1..3；转公开LT_ICFileCommand并保留完整uint64和UTF8路径长度，错误输出0。Stop释放handle并清事件缓存。原generation-only文件方法仍不授权新核。

ChatModel新增带FileCard快照的动作，复核当前代次/同ID完整binding；ID-only不能操作bound卡片，当前状态不再pending则Save/Reject拒绝，终态/断开拒绝。LanTrans既有卡片的保存、拒绝、取消按钮传快照，NSSavePanel回调保留打开时的FileCard，不按回调时的新ID/新绑定推断授权。原引擎继续检查不覆盖/路径/请求。legacy nil绑定仍走既有接口，无新native ABI/wire格式。

测试两层：synthetic BoundFileClient验证明确选定目标传完整绑定/路径，未选择无动作、同ID换native绑定后旧panel不能保存、ID-only不降级、状态/断开拒绝以及Cancel路由；真实test-only enable/publicOffer产生原核file_event→adapter缓存→model卡片，错误UI/native/peer/ID绑定均输出0拒绝且邀请保持state1，正确卡片Cancel走正式公开C API并回state6，终态重复拒绝。Python对端只认证并忽略此测试邀请，不打开TCP/不取文件；保留独立密码学聊天回归及R1真实JSON回放。

本轮实际完整集成检查退出0（/tmp/b5c2b2a-integration.log，含全check-ipmsg-core与公开Offer/Save TCP/JSON/聊天及新增动作）；直接以check-macos-app.sh同编译参数重编运行legacy ModelTests退出0，链接既有build/macos-app-test/libLanTransSession.a，不声称重建/通过完整legacy文件基线。其已知用户hex early EOF/准备态/last-card缺口保持。本轮不运行已知失败的完整文件工作区，用户三项tests/files不纳入。

范围：已连卡片动作与新核命令入口，生产仍不调用FilesEnable、不声明远端能力，源文件选择/图片入口不启用。只有test-only函数可本地Enable/Offer且测试归档限制loopback；正式无测试身份/端口/能力覆盖。真实Cancel证明在线原事件泵→卡片→命令，Save/Reject在本轮是模型路由/状态证据，真实新adapter正向Save/Reject及现场GUI尚待；底层公开Save字节流仍按B5C2A证据。下一B5C2B2B接能力/listener就绪、明确源文件选择的不可变会话绑定、在线保存/拒绝与重连，再hex/目录图片/12E2/13F。原92源/Windows/版本0.3.4不变，无用户客户端/生产Store/当前LAN/用户文件操作，B4F补证边界保持。

下一Windows审完整新SHA的动作快照/队列状态/取消及legacy兼容、测试边界和精确CI，在本Issue和对应PR双处回执。只静态审阅/CI，无需启动客户端或传文件；接收后Mac继续B5C2B2B，不合并/关闭/发行。正式包检查结果见追加。

最终 `bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 均退出0（/tmp/b5c2b2a-default.log、window.log、package.log）；`git diff --check`通过。窗口检查是无transport离线NSHostingView，不冒称实际GUI操作。legacy ModelTests实际命令：`xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_GUI_TEST -import-objc-header tests/session/SessionTest.h macos/SessionTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/ModelTests.swift build/macos-app-test/libLanTransSession.a -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/macos-app-test/model-tests`，随后 `build/macos-app-test/model-tests` 退出0。

## B5C2B2B1 新适配层在线保存/拒绝与重连（2026-12-01）

已核Issue79/PR80正式接收1c215b821bd27dada4cc26c2708e23dc1a5fcc43，精确CI46616409964双端及所有步骤success。继续B5C2B2B，先补在线文件证据B1，再B2接能力/listener就绪和不可变源选择；不因已有底层保存证明便直接启用按钮。

新增独立Python FileOracle，复用现有协议oracle的pack/parse/签名验证和cryptography，不调用产品文件codec/crypto，不导入用户未提交的tests/files。Python生成真实签名IPDict FILE offer，接收/认证Mac真实TCP请求、核UID/command/offer/fileID/offset，按请求key/packet IV逐字节发送17字节CTR流。仅临时身份、loopback、隔离目录；临时标记文件用于两测试进程阶段同步，保存前未见明确授权标记就收到TCP则失败。

Swift测试走真实已确认peer、原MessageCenter/runner、live adapter drain→metadata cache→ChatModel卡片→bound公开C API：Reject到state8；明确选择新临时目标Save到state5，落盘17字节与独立Python明文一致；第二合法offer保存到既有目标state7/error4，原内容不变且无.part。Stop/重新连接/重新确认身份后，以test-only helper重新Enable新的文件context，再从独立对端真实收存17字节；旧显示卡片及旧绑定动作不能操作新会话。

只新增测试及编译隔离的testEnableFiles帮手，不改变正式产品行为/原核wire或枚举。test helper在LANTRANS_ORIGINAL_CORE_TEST内，正式仍不Enable/广播能力/启用源选择/图片按钮。test-only Enable不代表能力协商通过，也不是Windows实机或GUI保存panel点击验收。原核到model的在线Save/Reject/Cancel/重连已由此检查覆盖，源选择授权/能力/listener就绪仍明确待B5C2B2B2。首次测试helper命名pending被已有SessionEvent局部变量遮蔽而编译失败，已改waitFileOffer，最终结果见追加。

已有legacy完整工作区hex early EOF/准备态/last-card和B4F现场补证边界保留，不跑/不称完整工作区全绿。用户三个tests/files修改不纳入，原92源/Windows/版本0.3.4不变；无用户客户端/生产Store/当前LAN/用户文件操作。不合并关闭发行。

下一Windows仅审独立oracle/实时adapter动作、保存落盘/防覆盖/重连及测试隔离/完整精确CI，Issue及对应PR双处回执，无需启动客户端或传文件。接收后Mac做B5C2B2B2能力/listener就绪与源选择授权，后续hex/目录图片/12E2/13F。

最终命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b1-integration-final.log，含全核心/真实文件/JSON/原独立聊天及新增在线Save/Reject/重连）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b1-default.log、/tmp/b5c2b2b1-package.log）；`git diff --check`通过。只测临时fixture，不启动正式应用；UI布局未改，本轮未重复离线渲染或已知hex失败的完整legacy文件工作区。

## B5C2B2B2 源选择快照与能力启用合同（2026-12-01）

已核Issue81/PR82正式接收0a8ff178467808d308276e6e7be06ecb60c7c52f，精确CI46622744689双端/全部步骤success。继续源选择授权；能力启用涉及既有wire字段，先写明输入合同并交审，生产启用留B5C2B2B3，不将公告options直接当授权或虚报整个能力阶段完成。

新增FileSourceBinding(UI generation/native generation/peer)，与具体transfer的FileBinding分开。SessionClient有显式bound offerFile入口，默认拒绝；原核client声明requiresBoundFileSource，generation-only offer不能降级。ChatModel只在当前明确文件就绪快照下捕获source，在选择返回时复核完整source/当前peer/代次/可发状态；NSOpenPanel闭包保留打开时快照。native adapter的io上再复核ready/handle、当前已Enable文件context代次、原核运行态代次和peer，最后公开LT_ICFileCommand Offer分配ID，错误清输出。Stop清context代次。legacy保持nativeGeneration0的本地快照/旧接口，旧ModelTests单独重编运行验证。

本地kind13只是Swift内部就绪事件合同，携完整source才可使bound client的模型fileSupported=true；普通文字kind4(exitCode1)不再能启用原核附件，身份/peer变更、断开/结束清source。正式adapter本轮没有发送kind13，仍不调用FilesEnable，不广播文件能力或开启附件按钮。测试显式合成就绪通知绑定真实test-only Enable结果，不能称远端能力协商已通过。

测试：假client验证同UI代次但native context换代后旧选择拒绝、完整source与目标路径传递、ID-only offer不降级；真实已Enable测试context，经生产offerFile→公开C API分配ID→live adapter卡片→Cancel，错误UI/native/peer源绑定输出0拒绝；重连后旧source直接到adapter也拒绝。前轮独立Python在线Save/Reject/防覆盖/重连与全核心/信任/聊天回归保持。最终命令结果见追加。

### 待审的能力启用合同（下一B5C2B2B3）

- 现状：CorePeerDirectory公告固定0x03c00000，密钥请求/回答为0x40500004；CoreProvidersDecodeAnswer只输出DER、丢弃capabilities。共享Discovery声明options informational，不能凭联系人行给出“文件已协商”。原Windows ipmsg.h既有FILEATTACHOPT=0x00200000、CAPFILEENCOPT=0x00040000、CAPIPDICTOPT=0x02000000，属于不同字段/能力，不能混同公钥回答的加密套件位。
- 下一步在原核目录保留与确切peer/端点/key ticket绑定的远端能力，按已有协议做能力判断，不在Swift重新解析原始wire。未知/不匹配/能力不足不启用；本机只有LT_ICFilesEnable真正成功、同native代次/peer持有listener/context才发kind13。打开TCP失败保留文字会话，发明确不可用状态，不声称可收文件。
- 本地公开能力/对端回答只能反映已就绪且受支持的真实功能；file lane停止、peer/端点替换、Stop/旧代次必须撤销源快照并禁用动作。仅普通文件，图片/目录不随普通文件开关自动宣称完成。现有hex request缺口需在正式双端文件验收前解决并单列测试；保留输入预算/签名/同Store pin，不绕过原授权。
- Windows本轮除审源选择代码/精确CI，请核以上既有位与Windows真实能力路径，反馈所需能力组合/拒绝降级和listener失败边界；只静态审阅，无需客户端或用户文件。下一Mac依回执实现native readiness/生产接线，不把此设计稿当已实现。

无用户客户端/生产Store/当前LAN/用户文件操作，原92源/Windows/版本0.3.4不变，用户三项tests/files不纳入。既有legacy hex early EOF/准备态/last-card与B4F补证仍保留，不称完整工作区全绿。不合并关闭发行；下一Windows在本Issue/PR双处回执后Mac做B5C2B2B3，再hex/目录图片/12E2/13F。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b2-integration.log，含全核心/真实Offer/Save/拒绝/取消/重连/源快照与原独立聊天）；`bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b2-default.log、window.log、package.log）；`git diff --check`通过。legacy ModelTests使用既有build/macos-app-test/libLanTransSession.a，以check-macos-app.sh相同swiftc参数重编并运行退出0（/tmp/b5c2b2b2-legacy-model.log）；未重建或宣称完整legacy文件工作区通过。窗口为无transport离线渲染，未实机点击源选择。

## B5C2B2B3A 原核能力观察与字段绑定（2026-12-01）

已核Issue83/PR84正式接收89a7053c8a54ca0414dbb018c413f13c930308d6，精确CI46630361550双端全steps success。依Windows完整合同开始B3，先实现原核能力观察A，再B处理真实listener/Enable/撤销及UI；本增量不把字段观察当授权/本机就绪。

复用ChatStore原公钥回答解析，增加可选capabilities重载，保留原两参C++方法与原校验/导入行为；新CoreProviders解码函数仅在完整回答/DER有效后输出原始uint32套件，失败cap清0。CorePeerDirectory收到真实v1 key answer后，在原offerPeer pin/端点检查成功的确切记录保留crypto mask。host options仍来自独立Discovery，绝不从其推导crypto。记录已有peer/key/address/port/ticket，另加不回绕cap_revision，crypto/有效presence变化、EXIT等推进；畸形回答/变端点/不符key清crypto，错误来源回答不覆盖。

新增只读公共LT_ICGetPeerFileCapabilities：显式generation+peer68字节，48字节固定宽度快照，含原options/crypto、native generation/ticket/revision/端点及分层flags：confirmed pin/lane1、同端点online2、host附件+加密附件+IPDict组合4、现代RSA/AES256/SHA256/IPDICT_CTR8、legacy RSA/AES256/SHA256/PACKETNO_IV16。它不打开TCP、不Enable、不广播、不发UI ready，不改变原FilesEnable/Command合同；所有flags齐也不能当本机已就绪或文件授权。旧generation/未知peer失败清整个输出，C11静态验证48字节及revision偏移32，正常包验证新符号。

真实报文回归扩展DiscoveryPumpTests：Windows既有参考65920006原样保留、confirmed前不置pin flag；同确认ticket/端点分开测试synthetic41d00004与完整host flags、错误来源回答无修改、40500004缺PACKETNO_IV、畸形回答撤crypto但保chat、host附件能力丢失、EXIT/重新ENTRY、端点替换清绑定，revision变化及旧generation全输出0。使用真实原收包/目录/Facade查询，不是只手写JSON。原全核心、独立Python在线文件/聊天与绑定回归保持。

### Windows下一项能力向量配合（B3A-W1）

仓库tests/protocol/crypto-capability-reference.txt及crypto-reference.md记录真实Windows GetCapa导出65920006；该值与现代40500004掩码交集是40100004（缺IPDICT_CTR），与legacy40900004交集完整。不能把synthetic41d00004当实际Windows回答。请Windows用已有合成keys/导出工具，核当前EngineService/消息路径在IPDict配置下实际发送的公钥回答/EC，以及现代IPDict与legacy0x60/0x62文件请求的套件位与编码，提供对应可核查fixture/命令/源码位置，说明是否在GetCapa后另OR IPDICT_CTR、配置/路径差异。不启动生产客户端、不读生产Store、不发LAN或用户文件；无需用户配合。若需新增fixture，独立Windows提交/PR关联本任务和精确SHA，反馈位置本Issue及对应PR，不混其他repo。

本轮只做观察和能力失效标记，尚未以revision门控/撤销活动file context、关闭或恢复TCP，也未自动调用FilesEnable、发布kind13或启用按钮。端口冲突保文字/撤销直接旧动作/恢复快照、图片独立禁用等仍为B3B要求；不得以旧原listener占用用例冒充本能力就绪集成已测。现有hex缺口、legacy准备态/last-card/early EOF及B4F补证保留，目录图片/12E2/13F待后续。

原92源/Windows/版本0.3.4不变，用户三项tests/files不纳入；只有测试身份/loopback/临时fixture，没有用户应用/生产Store/当前LAN操作。不合并关闭发行。下一Windows审新API/字段来源绑定/负向回归/精确CI并提供B3A-W1向量，在本Issue及对应PR双处回执；接收后Mac做B3B真正就绪与撤销接线。实际命令结果见追加。

最终命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b3a-integration.log，含全check-ipmsg-core及能力报文/在线文件/源绑定/独立聊天）；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh` 退出0（/tmp/b5c2b2b3a-chat.log，旧两参codec/Store/聊天路径）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b3a-default.log、package.log）；`git diff --check`通过。最后仅补confirmed前flag负向断言及整理头文件注释，按check-ipmsg-core.sh同clang++参数重新链接运行DiscoveryPumpTests退出0（/tmp/b5c2b2b3a-capabilities-final.log），未并行读写原核归档。未重跑已知hex失败的完整legacy文件工作区，不将旧聊天通过扩大为文件全绿。

## B5C2B2B3AR1 自然离线能力修订号P2（2026-12-01）

Windows在Issue85/PR86审完整2db7b3fac358ae89639d8b525d2478ce4818a3d8暂不接收：LT_DTick自然45秒离线只清online、未推进cap_revision，不能给下一就绪/撤销层提供一致失效版本。本轮先修P2，不进入B3B。旧CI46637392579交接时仍运行，不称父提交已验收。

CorePeerDirectory::tick在生产Discovery在线状态确实变化的原分支，按该contact的peer调用现有updateCapabilities(peer,nil)，推进revision并沿用不可回绕处理；保留crypto/ticket/host选项。只有状态变化推进，读取和同状态重复tick不任意加版本；EXIT的已有分支保持。

PresenceTests沿用既有TimedDirectory测试时钟和真实生产routePacket/Directory/Discovery状态：测试providers/独立临时Store、真实ENTRY及有效41d00004公钥回答/确认pin形成flags31观察；无EXIT/新报文，last_seen=1，time45000仍在线且revision不变，time45001自然离线，online清零/revision增加而ticket/crypto/options保持；重复读取及time45002 tick版本稳定，time45003 ENTRY恢复全观察且revision再次增加。无需等待45秒或实体LAN，不增加生产身份/时钟覆盖。

### B3A-W1状态与后续策略修正

Windows反馈为STATIC_ONLY：尚未运行导出工具或新增向量/提交，不能称W1完成。静态核GetCapa和v1公钥回答/签名EC保留65920006，未见本机cap额外OR现代CTR；现代envelope EF固定含CTR与声明EC是不同字段。Windows普通文件实际路径多为legacy0x62，0x60用于对应模式，body套件AES256|PACKETNO_IV，envelope41900004/base64或40900004/hex。故B3A的现代flag8仅表示声明中该位存在，缺它不能反推Windows不支持现代格式，也不能把全部flags31作为最终双端就绪政策。下一B3B必须依据真实路径/向量确定，不要求错误套件使真实Windows永久不就绪、不以synthetic41d00004冒充Windows声明、不回退无认证明文/SHA1；hex缺口仍须真实修复。

Windows下一步复审新完整SHA/精确CI及自然超时回归，在本Issue/对应PR双处回执。W1另请用已有合成keys/导出路径补实际回答EC及0x60/0x62两种编码fixture，反馈可核命令/源码位置/独立PR，仍不启动生产客户端/读Store/发LAN或用户文件，无需用户配合。接收及字段证据明确后owner=Mac做B3B真实Enable/listener/修订号门控与撤销、失败保文字/恢复、图片独立禁用，再hex/目录图片/12E2/13F。

原92源/Windows/版本0.3.4不变，用户三项tests/files改动不纳入；既有legacy hex/准备态last-card/early EOF和B4F补证边界保持。仅test身份/隔离Store/loopback或内存路由；正式不Enable、不广播能力、不发kind13或开按钮，不合并关闭发行。实际最终命令结果见追加。

最终命令结果：`bash tools/check-ipmsg-core.sh` 退出0（/tmp/b5c2b2b3ar1-core.log）；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b3ar1-integration.log，含全核心/新增确定性超时及原在线文件/源绑定/独立聊天）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b3ar1-default.log、package.log）；`git diff --check`通过。只修离线状态分支/测试，未重跑已知hex失败的完整legacy文件工作区，未声称其通过；未新增Windows向量。

## B5C2B2B3AR2 离线窗口检查有界诊断（2026-12-01）

Windows已核R1完整c47bc4183ac7cfa3ce5060434decf55f4840c5de自然离线P2源码修复，但CI46640335351最终cancelled：Windows全steps成功，macOS在离线window步骤耗尽20分钟。直接读取check-run142617504008 annotations确认20m0s执行超时；job时间显示该步骤11:52:56开始后未完成，旧脚本同时包含swiftc与渲染binary、无阶段输出，不能据此断言卡在编译还是AppKit/布局/绘图，也不能说后续集成/综合检查成功。

本增量不再提高总job预算（仍20分钟）。新增POSIX run-check-stage.py：命令argv直接执行、独立session/process group，日志立即输出stage/deadline/elapsed；compile180秒、render60秒，超时124，原非零退出码保留。失败、超时及TERM/INT取消清理本次自建进程组，先TERM等最多3秒再KILL并回收直接子进程；清理期间屏蔽二次TERM/INT，不扫描/终止其他应用或runner。普通失败也清残留子进程。window步骤另有6分钟CI上限，保留完整编译和真实NSHostingView/位图/PNG验证。

WindowRender加标准错误即时阶段日志：app-init/app-ready、icon-load、activation-policy、fixture-model、hosting-view、window-create、layout、bitmap-allocation、cache-display、png-encode/write、cleanup/complete。输出仍为真实窗口PNG，运行前只移除build/ipmsg-core/window.png旧生成物，避免失败时复用旧图；不生成替代图片或跳过布局。fixture明确设置window不自动release、清contentView/close及model.shutdown，仍不实例化网络transport或生产Store。

新增CheckStageTests合成子进程：成功输出/退出0、退出7保持、失败父进程遗留子进程的清理、忽略TERM的父子进程超时124及取消143，验证无仍运行fixture进程（僵尸视为已终止）；每例有外层时间界限。测试只在检查自身临时目录/自有process group，不用pkill/宽泛PID扫描。window脚本每次执行这些检查后再编译/渲染，未删旧模型断言/图像输出。

本地 `python3 tests/session/CheckStageTests.py` 初版退出0；完善普通失败子进程清理后，最终 `bash tools/check-original-core-window.sh` 退出0（/tmp/b3ar2-window-final.log），完整新fixtures均通过，compile1.6秒/render0.7秒。`bash -n tools/check-original-core-window.sh`、`git diff --check`通过；检查新PNG签名/IHDR为2080x1440、196115字节。旧版记录 /tmp/b3ar2-window.log 亦退出0，不将旧版结果冒充最终版。本轮没有本地复现云端卡住，根因仍待新云端日志确认；本增量保证卡住及时失败/定位，不把本地成功当新head云端收口。

只改检查工具、fixture、workflow与文档，产品/原核P2源码/Windows/原92源/版本0.3.4不变；本地未重跑未变产品全套，新完整SHA云端须跑全部。用户三项tests/files不纳入，legacy hex/准备态last-card/early EOF和B4F补证保持。无用户客户端/生产Store/LAN/用户文件操作；正式附件仍关闭。

下一Windows审有界runner/自有进程清理、阶段日志、实际渲染覆盖及新精确SHA完整CI，在本Issue与对应PR双处回执；失败按新stage反馈，不能仅将总预算再次增加。W1仍STATIC_ONLY/实际Windows合成向量待独立提交，EF/EC字段分层不改。CI及R1范围接收且字段证据明确后Mac再B3B实际就绪/Enable/旧动作撤销/图片隔离，再hex/目录图片/12E2/13F。无需启动客户端或用户配合，不合并关闭发行。

最终复核：补充NaN/Infinity/0/负deadline在启动前拒绝的用例后，`bash tools/check-original-core-window.sh` 再次退出0（/tmp/b3ar2-window-verified.log，含最终runner fixtures、compile1.6秒/render0.7秒及真实PNG），`git diff --check`通过。此为有界检查/诊断收口的本地证据；新head完整云端结果仍须另核，不标CI成功或R1正式接收。

## B5H1 既有legacy hex请求兼容收口（2026-12-01）

已核PR90/Issue89正式接收4c7a3de460220abb888f839d19055110133ccef8：能力观察/自然离线P2/有界窗口诊断在该head收口，精确CI46647713145双端全steps成功。B3B仍依赖Windows W1真实向量（当前STATIC_ONLY），为继续推进，提前处理计划内独立hex缺口，编号13E2B5H1；不替代W1/B3B验收，不开启正式附件。

MacFiles::parseLegacyRequest原只接受41900004/base64，现接受既有Windows40900004/hex。复用已有number(hex)严格解析每个字节对，输入非空/偶数/至多2048字符；分派仅按精确419或409值，后续wrapped/signature256字节、CBC ciphertext非空/16字节对齐/<=1024、同UID/端点/pin、RSA2048 unwrap、AES256-CBC packet IV、SHA256/NUL、授权grant和连续CTR文件体全保持。没有增加协议/算法或NOENC/SHA1/plaintext回退，现代IPDict路径不变；同时覆盖大写hex0x60与小写hex0x62。

新增受版本控制的独立Python OriginalCoreLegacyFileOracle，复用既有测试oracle的pack/parse/cryptography primitives，不用产品crypto/codec或未提交tests/files。真实live adapter源选择/公开Offer发原核FILE，对端构造legacy CBC请求，认证后读连续CTR（0x62含加密header、0x60直接body）。base64/hex ×0x60/0x62 ×0/900字节JSON命名fixture共8组逐字节一致，native state4/completed正确，消耗后重放无字节。hex0x62/900另测odd/非hex/错误RSA长度/超大cipher/不支持suite/编码标签混淆/签名/身份8类拒绝无源码字节，随后正确请求仍成功。此独立Python证据不等于W1真实Windows导出fixture。

验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5hex-integration.log，内含全核心、8组真实原核legacy矩阵、负向及已有在线保存/拒绝/取消/重连/源绑定/独立聊天）。`bash tools/build-macos-app.sh test` 退出0（/tmp/b5hex-legacy-build.log）。基于当前工作区用户三项既有fixture改动，`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-files.sh` 和同前缀`bash tools/check-macos-images.sh` 均退出0（/tmp/b5hex-files.log、images.log），20交替/双向0/17/65537/64MiB、0x60/62/base64/hex、授权拒绝/目标不覆盖/取消超时重连及PNG/JPEG/GIF/BMP字节/预览检查通过。此前明确的hex early EOF本轮不再复现；历史last-card/初始准备态偶发问题未作为已修复，不因本轮通过宣称长期稳定。

`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5hex-default.log、package.log）；git diff --check通过。工作区三文件tests/files/FileIntegration.swift、FilePeerTests.py、ImagePeerTests.py完整保留，不stage/不改写/不纳入PR；本地工作区测试结果与新增可在干净CI复现的独立矩阵分开报告。没有把未提交fixture称作本PR的云端覆盖。

只改复用MacFiles公共解析分派及原核独立测试，原92源/Windows/版本0.3.4不变；无用户客户端/生产Store/当前LAN/用户文件操作。旧图片回归通过不等于新原核Swift图片入口已启用或目录/Windows实机已验收，正式附件按钮仍关闭；B4F现场补证保持。

下一Windows审H1精确suite/编码边界、复用认证/授权不降级、独立矩阵与工作区测试证据边界、精确SHA双端CI，在本Issue/对应PR双处回执。仅静态/合成，不需启动生产客户端或用户配合。W1实际能力/回答EC/legacy请求向量仍独立待Windows提交关联Issue85，不以本Pythonoracle冒充完成；字段证据明确且接收后Mac继续B3B真listener/Enable/revision门控撤销与恢复/图片隔离，再目录图片/12E2/13F。不合并关闭发行。

## B5C2B2B3B1 已审向量整合与图片发送门控（2026-12-01）

H1/PR92完整a0ea13025174ef2e7b90128be3b7b3a4e6f4bc58已获Windows正式接收，精确CI46653490300双端全steps success。Windows W1/PR93完整874ed18703b43d7636d33a4ec34e3f42ddb3b948（base4c7a3de460220abb888f839d19055110133ccef8）六文件经Mac静态/独立验证及精确CI46654542231双端全steps success，已在Issue85/PR93正式接收合成范围，W1不再STATIC_ONLY。

Mac实际审阅：fetch pull/93/head到独立remote ref，不覆盖工作区；git diff --check原base..SHA退出0。按精确SHA导出四个Python/fixture/TEST keys文件至隔离临时目录，build/crypto-python/bin/python运行verify_file_capabilities.py退出0（/tmp/lantrans-w1-mac-verification.log）；独立核fixture SHA256 7d60ca68c86f9ab7cbf0266a41fdeb854ef74e70d732c2c6925226b015b9bd36。核公钥格式/EC65920006与EF00500004、RSA/CTR签名和四legacy0x60/62/base64/hex的RSA/CBC/PKCS7/SHA256/body。未在Mac运行Windows编码器，不冒称实机/生产配置或会Send的公钥handler已验证。后续不能要求EC含CTR或flags31，须分离真实声明与实际请求路径。

在H1上cherry-pick已审Windows六文件，依赖提交62fff88001d83459ab111b8528801268f04285cc；逐文件Git blob与原874ed187...完全相同，未混入旧Windows工作区修改，也未合并/关闭任何PR。原H1与W1固定/新生成向量将在本新head同一CI基线验证。

本B3B首增量落实Windows要求的图片发送独立门控：SessionClient supportsImageSend独立于普通文件，默认true保持既有legacy，原核transport明确false；ChatModel.canOfferImage与直接sendImage入口都检查该能力；图片按钮用独立条件，普通文件可用时页脚不宣称50MiB图片功能。普通文件offer/保存不改。原核集成在真实已Enable测试context+合成kind13普通文件ready后，断言canOfferFile=true但canOfferImage=false，直接调用sendImage不占fileSubmitting/不建preview，随后正常文件Offer/Cancel及8组合/Save/Reject/重连均保持。

只控制图片发送入口，不把旧图片回归或这个gate当新原核图片迁移/完整图片接收意图/目录已完成。正式kind13仍未自动发布，真实listener/Enable/revision/context失效撤销/端口冲突保文字及恢复仍待B3B2，当前附件按钮继续关闭。

验证：整合后`build/crypto-python/bin/python tests/protocol/verify_file_capabilities.py tests/protocol/file-capability-reference.txt`退出0；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b3b1-integration.log，含全核心/新门控/H1独立矩阵及在线文件/源绑定/聊天）；同前缀`bash tools/check-macos-images.sh`退出0（/tmp/b3b1-images.log，当前工作区legacy模型/图片字节/预览，未提交fixture不冒称云端覆盖）；`bash tools/build-macos-app.sh production`退出0（/tmp/b3b1-default.log），其余最终结果见追加。没有在Mac重跑Windows生成器，新head完整CI须另核。

用户三项tests/files已有改动保持/不stage；原92源/Windows生产源码/版本0.3.4不变，无生产Store/用户客户端/当前LAN/用户文件操作。H1本轮已收口hex，但历史准备态/last-card偶发与B4F现场补证仍保留；目录/图片迁移、12E2/13F未完成。

下一Windows审本新head媒体门控与六文件已审依赖的集成、精确CI，在本Issue及对应PR双处回执；无需启动生产客户端或用户配合。接收后owner=Mac做B3B2真就绪与撤销，不再要求Windows重新从零生成已完成W1。不合并关闭发行。

最终 `bash tools/check-original-core-window.sh` 退出0（/tmp/b3b1-window.log，含有界runner测试、实际SwiftUI/PNG渲染）；`python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b3b1-package.log）；`git diff --check`通过。新head CI待结果，不借W1/H1父提交成功替代组合head验证，未实际启用生产附件。

## 13F3-D8 传输日志与能力缓存定位

PR125公开Windows原编码器向量及真实缓存接收复现已由Mac离线核对：fresh请求通过同生产解析/一次grant，旧keyCapa40500004生成的00c00062/40100004在outer拒绝。用户实际失败仍需本次两端参数对应，不能以测试证明唯一现场原因。当前开发[有界传输日志](reviews/task-013f3-transfer-journal.md)：Mac默认本地滚动保存，诊断导出跨启动最近记录、运行hash、方向/offer/packet、能力及原错误阶段；Windows配套记录本端实际cached/advertised/selected值并安全修协商。保持原trust/checked/grant，不清cache/pin或接受明文。大分支完成后一次集中CI，不逐小项等待；当前不派重复用户试传。
