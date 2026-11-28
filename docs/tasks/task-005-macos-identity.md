# 任务 5：Mac 稳定设备身份与重复启动验证

状态：**任务 5 已由 Windows 派发端接收通过并归档（2026-11-29）。** 已审阅真机回执 `03e1ece`：用户按审阅后的 `d701cef` 连续运行新入口两次，报告身份/目标一致、两次自然到期回应成功，用户确认 Windows 为同一个 REAL DEV 联系人。验收范围及证据限制见文末，原值留本机。此前代码接收记录保留。

## 目标与范围

首次 Windows/Mac 定向发现已通过，但使用的是独立 TEST 探针的固定身份。下一步交付未来 Mac 客户端可复用的机器身份提供器，并在独立开发入口中验证重复启动仍为同一联系人。本轮不要求完整 Xcode、新 GUI、广播、聊天或附件；无需重复安装已通过的 CLT。不改 Windows 生产身份、能力协商、产品版本和现有测试入口的固定身份语义。

## 身份合同

1. 在 `platform/macos/` 建立系统适配。用当前 SDK 的系统 API 读取机器级 UUID，核实并记录具体 API、可用系统范围和实际链接项。不要通过外部命令解析系统输出，也不用用户名、主机名、IP、网卡地址或每次随机数作为设备主键。
2. UUID 规范化为 32 个小写 ASCII 十六进制字节；只允许约定的 UUID 分隔符/外围空白，拒绝空值、全 0、全 f、非 ASCII、错误长度及非法字符。具体接受语法写入文档并固定测试。
3. Mac 材料固定为 UTF-8/ASCII 字节 `LanTrans/device/macos/v1\n` 后接规范化 UUID，**无尾换行、无 NUL**。SHA-256 后输出 `LT3-` 加 64 个小写十六进制字节；联系人 ID 沿用 `device-<hash>`。Mac 域与 Windows 域有意不同，不修改 `core/DeviceIdentity.cpp`。
4. 使用现有 SDK 中可用的 SHA-256 实现，记录选择依据；不要自行实现密码算法或为此安装额外运行库。该 token 是稳定标识，不是认证，也不保证虚拟机克隆或主板更换后的身份连续性。
5. 读取/校验/哈希失败须返回明确错误，不回退到公共固定身份、随机身份或静默新建标识。原始 UUID 不上网，不写报告/错误日志，不进入公开 Git；本机 token 日志仍按设备资料处理。
6. 提供器对外遵守现有固定宽度、显式长度 C ABI 规则，明确缓冲区容量、失败输出和所有权。生产 API 不接受 UUID/token 覆盖参数或环境变量。纯转换与失败注入可在内部单元测试使用合成输入；固定探针身份继续仅限测试目标。

## 接入与可参与入口

- 保留任务 4 的固定 TEST 探针和回环自动化；新增使用真实提供器的独立开发目标及 `.command` 入口，清楚标记开发用途，与原入口名称区分。不得把“真实身份模式”做成生产引擎的任意身份覆盖功能。
- 尽量复用既有发现编解码、状态机和启动器通用逻辑；不要复制整套协议。只向用户明确输入的 Windows IPv4:2425 定向发送，不扫描或新增广播。
- 沿用默认 90 秒、最长 180 秒、目标来源校验、取消退出 130、无回应非零、子进程清理和报告约定。报告区分自动回应与用户 Windows 观察，不将固定 TEST 账号误作真实身份账号。
- 提供离线身份检查：两个独立进程读取本机身份并在本机比较，仅公开记录相等/格式是否有效，不公开原始值。此检查不要求用户联网。
- 更新用户操作卡：先退出旧固定身份探针，再运行新入口两次；Windows 应显示同一真实身份联系人。旧 TEST 联系人可能暂时保留，应注明其名称，不能将其当成真实身份重复项。用户名/主机名变化不改变设备主键；不要求用户真的改系统名或断网。

## 检查与回传

1. 单元测试覆盖合成 UUID 规范化、拒绝边界、精确材料字节、独立工具预先计算的 SHA-256 固定向量、缓冲区/失败输出；不要只用同一实现自算预期结果。
2. 在 Mac 本机执行原有工具链/portable/C11/UDP/launcher 检查及新增身份检查，运行适用的 ASan/UBSan；现有双平台 CI 保持通过，为新模块加入 Mac 自动检查。CI 不输出机器 UUID 或真实 token。
3. 两个独立本机进程读取的真实身份一致，生产接口无覆盖入口；记录命令、退出码及依赖增量，原始日志留忽略的 build/。
4. 真机重复启动由用户在实现交回审阅后参与。Mac Agent 能正常执行的检查先完成；受工具限制的 Terminal UI 不绕过、不预填用户观察，也不因尚未进行双机观察而阻塞代码回传。
5. 提交实现、测试、API/材料说明和操作卡，在交接记录提交号、实际已测/未测项、错误及下一步。Windows 派发端负责审阅、回归和接收，不提前声明正式 Mac 产品完成。

## 后续顺序

本项验收后进行同一真实身份的两次启动配对观察，再进入聊天。Windows 端负责另行准备现有引擎的签名/加密封装参考向量；这些输入尚未交付，本轮 Mac 不等待它们，也不自行猜测密码协议或降低 Windows 能力。

## Mac 实现回执（2026-11-28，America/Los_Angeles）

实现提交 `main` / `0a0491b`，接单基线 `58d85a0`。新增 `platform/macos/MacIdentity.h/.cpp` 和私有转换/失败注入测试接缝；生产 C ABI 仅有 LT_MacIdentityRead，不接受 UUID/token 参数、环境配置或随机/公共备用身份。原始 UUID 通过 IOKit/CF 系统 API 读取并仅在内存参与处理，不调用外部命令读取，不上网或写入报告。完整 API/语法/材料与依赖依据见 `docs/macos-identity.md`。

模块以 macOS 12.0 为 API 构建基线（kIOMainPortDefault 的 SDK availability）；实际本机 macOS 27.0 / SDK 27.2、CLT Clang 21。显式链接 IOKit/CoreFoundation，SHA-256 为系统 CommonCrypto，otool 已核对系统链接，无新增依赖安装。材料严格为 25 字节域前缀（含一个 LF）+32 字节规范化 UUID=57 字节，无尾换行/NUL。Mac 域与 Windows 域分离，未改 Windows 身份、能力协商和产品版本。

### 正常与离线检查

- `bash tools/check-macos.sh --swift`：退出 0，包含最小 C++ 与 Swift 桥接。
- `bash tools/check-portable.sh`：退出 0，v1/IPDict/发现/C11 原回归通过。
- `bash tools/check-lan-launcher.sh`：退出 0，原固定 TEST UDP/launcher 及含空格/中文路径、参数、回应/静默/无关来源/取消报告保持通过。
- `bash tools/check-identity-launcher.sh`：退出 0；包含合成 UUID 语法/拒绝、精确材料、两个独立 hashlib 预计算固定向量、buffer/读取/UUID/哈希失败输出、真实 C11 ABI、本机两个独立进程读取比较（equal=true、format_valid=true，不输出值），以及真实身份 DEV 入口回环多次启动一致/匹配目标/静默/无关来源/回应后取消。

### ASan/UBSan 与日志

portable、固定 launcher、身份 launcher 三入口以 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 顺序运行，均退出 0，无 sanitizer 报错。日志为 `build/macos-task5-58d85a0/` 的 toolchain.log、portable.log、fixed-launcher.log、identity-launcher.log 及对应 *-sanitizers.log，环境与链接为 environment-and-links.log。真实身份报告留本机 `build/identity-lan-test-*`，索引 `build/macos-identity/launcher-evidence.json`；真实 token 不公开提交，也不出现在 CI 输出/失败断言中。

### 入口与未验证范围

新入口 **`tools/Start-Mac-Identity-Lan-Test.command`**，名称 **LanTrans Mac REAL DEV**、identity_mode=machine_uuid，报告目录与旧固定 TEST 区分；复用通用启动脚本及同一发现网络实现。保留旧入口和固定测试语义；真实目标排除固定身份函数/self-test 入口，不提供身份覆盖命令行。90/180 秒、目标来源过滤、取消 130、非回应非零、作业组回收和报告/用户观察分离规则不变。

本轮只对自建回环与离线提供器做自动检查；没有连接用户 Windows 目标，没有预填真实身份两次启动的 Windows 观察。新入口原生 Terminal 仍受工具限制，未绕过；真实跨机两次配对由派发端审阅回传后组织。用户卡已加入“先退出旧 TEST，运行 REAL DEV 两次并比对同一联系人”的区别，旧 TEST 历史条目不是本轮真实身份重复项。无 GUI/聊天/附件/广播或正式产品交付声明。

### 云端结果

运行代码 `0a0491b` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46191085009) **completed/success，两个平台任务均全部通过**，Mac 新增 stable machine identity/DEV 入口步骤成功；Windows 原产品、上游参考、共享/C11 回归保持成功。本机保存步骤证据 `build/macos-task5-58d85a0/ci-result.json`。Windows 本机未在此 Mac 执行；新增 IOKit 模块仅由 Mac 自动检查编译运行。无本轮未解决自动检查失败或依赖缺项。派发端负责审阅/接收并决定用户两次配对安排。

## Windows 派发端接收（2026-11-29）

已快进同步到 `b43b626`，审阅系统属性类型/ASCII 转换与释放、UUID 语法/精确域材料、失败不降级、C ABI 缓冲区语义、固定与真实身份的编译隔离、启动器复用及目标来源/取消/报告规则，未发现阻塞本轮代码接收的问题。

- Windows 本机 `powershell -NoProfile -ExecutionPolicy Bypass -File tools/check-portable.ps1` 退出 0：MSVC 严格编译的 v1/IPDict/发现及真正 C11 调用全部通过，覆盖本轮 ProbeSupport/TestSupport 拆分后的共享检查。
- Windows Python hashlib 独立重算两个合成向量，57 字节材料与预期 token 均一致；Git Bash `bash -n` 检查五个新增/调整启动及身份构建脚本通过，Python 新测试语法通过。`git diff --check` 无错误。
- 经 GitHub API 独立核实 CI 46191085009 对应完整实现 SHA `0a0491bfe30d8ce03f824a0843e755f127134350`，Windows 与 Mac 两任务及步骤全部 success。未将回执文档的 skip-ci 提交当成新的运行代码检查。
- `app/`、`core/`、`win7/`、`assets/` 与 VERSION.txt 对本轮基线无差异。此 Windows 环境未运行 IOKit/真实 Mac 身份提供器；Mac 本机与 sanitizer 结果按回执接收，云端结果已独立核实。

下一步使用操作卡的新 REAL DEV 入口完成两次真实 Windows 配对，每次默认 90 秒。保留两份本机报告和 Windows 联系人观察，核对同一 token、同一联系人及两次有效目标回应。该用户步骤完成前，任务 5 仅代码/自动检查通过，不标记真实身份跨机稳定性已验收。Mac 无需等待或开展新协议实现，先协助用户保存证据即可。

## 两次用户辅助真实身份配对通过（2026-11-28，America/Los_Angeles）

本机快进同步 `main` / `d701cef` 后按操作卡协助用户执行；检查新入口执行权限/LF/脚本语法，未重复安装或改协议。执行前没有探针在运行。用户亲自运行 `Start-Mac-Identity-Lan-Test.command` 两次，Windows 侧明确反馈“同一个”联系人；此为用户文字观察，未归档截图，也没有声称工具读取 Terminal/Windows UI。

实际报告为本机 `build/identity-lan-test-20261128-133235-82192/`、`build/identity-lan-test-20261128-133702-82327/`，源码均 `d701cef`、identity_mode=machine_uuid、duration_ms=90000；preflight/probe/launcher 均退出 0，reason=target_responded、target_response=1，RESULT 为自然 deadline，真实来源匹配同一目标/2425 端口。第一轮发送 25/接收 30，第二轮发送 25/接收 31；两轮 invalid/unsupported/unrelated 均 0。

本机比对：tokens_equal=true、same_target=true、not_fixed_test_identity=true，不公开 UUID/token/IP/设备 ID。比较证据为 `build/task5-user-pair-d701cef/comparison-final.json`；两份报告另附 user-observation.json。生成的 report.txt 内 windows_contact=not_confirmed 保持原样，未改写成自动视觉证据。两次有效回应+相同真实 token+用户同一联系人观察支持本轮重复启动配对通过，旧 TEST 条目不计入该结论。

本次仅补充真机回执，无运行代码/版本变化，不重跑已有代码 CI。开发探针不等于聊天/附件/广播/GUI 或正式产品完成；回交派发端接收与安排，未自行开展新协议任务。

## Windows 真机回执接收（2026-11-29）

已同步并审阅 `03e1ece`，四个文档的更新与既定操作卡及代码接收范围一致。接受两份 90000 ms 自然到期/指定来源回应/退出 0 的报告摘要、tokens_equal/same_target/not_fixed_test_identity 比较结果和用户“同一个”联系人观察，任务 5 的两次真实身份启动配对通过，连同此前代码接收归档。本轮没有发现需要退回修改的矛盾或阻塞项。

原始报告和比较 JSON 留在 Mac 本机，本 Windows 派发端未直接读取，Windows 截图未归档；因此这里接收的是回执和用户辅助观察，不是独立重跑或自动视觉验证。结论不扩展到系统重启、睡眠唤醒、换网、长时间在线、广播或聊天/附件。回传只有文档，无产品/版本变化，diff 检查通过，不重复构建或 CI。

下一阶段进入聊天协议准备：Windows 端先生成现有引擎的签名/加密封装参考向量与验证说明，再独立派发 Mac 实现任务。目前没有交付这些新输入，Mac 不需自行猜测实现、重复测试任务 5 或安装依赖；用户本轮无需继续操作。
