# 任务 5：Mac 稳定机器身份

本轮新增 `platform/macos/MacIdentity.h/.cpp` 与私有 `IdentityInternal.*`，供未来 Mac 客户端复用。Windows 的 `core/DeviceIdentity.cpp`、现有协议/能力协商和产品版本保持不变；正式 Mac 客户端尚未建立。本模块不提供 UUID/token 配置、命令行或环境变量覆盖，不读用户名、主机名、IP/MAC 地址、安装目录或随机数，不写持久化备用标识。

## 系统 API 与依赖

读取链路：`IOServiceMatching("IOPlatformExpertDevice")` → `IOServiceGetMatchingService(kIOMainPortDefault, ...)` → `IORegistryEntryCreateCFProperty(..., CFSTR(kIOPlatformUUIDKey), ...)`。读取机器级 IORegistry 的 `IOPlatformUUID` 字符串；通过 `CFGetTypeID` 检查类型、`CFStringGetBytes(kCFStringEncodingASCII, lossByte=0)` 按显式长度转换，拒绝非 ASCII、截断及内嵌 NUL。没有调用 ioreg/system_profiler 或解析任何命令输出。

核对当前 SDK 的 `IOKit.framework/Headers/IOKitLib.h`：`kIOMainPortDefault` 标记 macOS 12.0 起可用；GetMatchingService 消耗 matching 的一个引用，返回的 service 需由调用方释放；CreateCFProperty 返回需 CFRelease 的属性。实现分别消费/释放这些对象，在全部正常/错误路径释放 service/property。`IOKitKeys.h` 定义 UUID 属性名。本模块以 `-mmacosx-version-min=12.0` 构建，开发目标为原生 Apple Silicon；这是本模块选择的 API 基线，不是已发布产品最低系统版本。属性缺失/类型不符不会以其他标识降级。

SHA-256 使用 SDK `CommonCrypto/CommonDigest.h` 的 `CC_SHA256`（头文件标记 macOS 10.4 起可用），直接散列精确材料，不自行实现密码算法。显式链接 `-framework IOKit -framework CoreFoundation`，CommonCrypto 符号由系统库提供；`otool -L` 已核对 IOKit、CoreFoundation、libc++、libSystem，无额外库安装或第三方 runtime。当前实机为 macOS 27.0 / SDK 27.2，其他环境以 CI 结果和实际读到属性为准，不承诺所有 VM 都提供有效 UUID。

## 规范化与材料合同

接受语法为：去除外围六种 ASCII 空白（SP/TAB/CR/LF/FF/VT）后，可有一对完整外围 `{}`，括号内必须是 32 个 hex 字符或标准 `8-4-4-4-12` 连字符形式。hex 大小写均接受，输出 32 个小写 ASCII hex。括号内部不允许空白，连字符只能位于标准四个位置；重复/不配对括号、零长度、错误长度、非法字符、非 ASCII、NUL、全 0/全 f 均拒绝。不会像宽松过滤器一样任意丢弃分隔符或内部空白。

材料是 **57 字节**：25 字节的域前缀（24 字节 ASCII `LanTrans/device/macos/v1` 后接一个 LF，0x0a），再接 32 字节规范化 UUID。这里的换行是单个实际 LF，不是反斜线和字母 n；UUID 后无换行、无 NUL。SHA-256 后编码为 `LT3-` 加 64 个小写 hex 字节，联系人映射仍由共享发现模块生成 `device-<hash>`。Mac 域有意与 Windows 的 `LanTrans/device/v1` 不同，没有修改 Windows 机器身份算法。

该 token 仅为稳定标识，不是认证。系统 UUID 不变时重启/改名/换 IP/换端口不会改变材料；虚拟机克隆若保留相同硬件 UUID 可得到相同 token，主板/虚拟机 UUID 变化则可能改变 token，不保证这些情况下连续性，也不偷偷回退随机或公共身份。

## C ABI 与失败输出

生产 C ABI 只有 `int32_t LT_MacIdentityRead(uint8_t *output, uint32_t capacity, uint32_t *length)`。调用者拥有缓冲区，无需跨库 free；成功恰好写 68 字节 ASCII、不写 NUL，length=68。输出与 length 应是有效、独立的调用方存储。

| 状态 | 含义和输出 |
| --- | --- |
| OK=0 | 成功，68 字节 token |
| ARGUMENT=1 | 缺少 length 或 NULL/非零 capacity 等错误；length=0 |
| READ=2 | IOKit 读取失败，不回退；length=0 |
| UUID=3 | 类型/ASCII/规范化/值无效，不回退；length=0 |
| HASH=4 | SHA-256 失败，不回退；length=0 |
| BUFFER=5 | 容量不足，包括 NULL/0 查询；length=68，不读取机器属性 |

入口清零前 min(capacity,68) 个可写字节，失败不留下部分 token，68 字节外不写；参数本身必须对应有效存储。查询只返回固定所需长度，不表示系统读取已成功。内部实现不分配 C++ 字符串或跨 ABI 对象；异常/硬件原值不会作为错误文本输出。原始 UUID 只在内部短期内存参与规范化/哈希，不上网、不写报告或日志。实际 token 按设备信息留在本机忽略目录，禁止公开贴出原始日志。

`IdentityInternal.h` 为非安装的 C++ 实现/单元测试接缝，纯转换和 reader/hash 失败注入仅在内部测试调用；生产入口始终绑定实际 IOKit/系统 SHA-256，没有接受合成 UUID 的 C 函数或环境配置。

## 独立开发入口与复用

新入口 `tools/Start-Mac-Identity-Lan-Test.command`，显示 `LanTrans Mac REAL DEV`，报告写入 `build/identity-lan-test-*`、identity_mode=machine_uuid。原 `Start-Mac-Lan-Test.command` 仍为固定身份、名称 `LanTrans Mac TEST`、build/lan-test-*、identity_mode=fixed_test。

两个薄入口复用 `mac-lan-test-common.sh` 的输入校验、90 秒默认/180 秒上限、指定端点回应、取消 130、子作业组清理、分阶段退出码和报告规则。新入口自动执行 `check-macos-identity.sh`，构建提供器并做离线/单元/C11 检查，再运行独立 `real-identity-probe`。探针复用任务 3/4 的同一网络源文件及 shared 编解码/状态机；通过独立编译目标绑定提供器。真实目标编译时排除固定身份辅助函数和 self-test 入口，未把 TEST 身份变成生产运行时覆盖参数。

新开发目标启动明确打印 DEV REAL MACHINE IDENTITY；没有正式 GUI、广播或聊天/附件能力，只发送给用户显式指定目标。现有 TEST 自测/回环保持原语义。报告依旧区分 target_response 和 windows_contact=not_confirmed，不用旧 TEST 联系人代替真实身份联系人。新入口的真实 Windows 配对须在派发端审阅交回后由用户参与，本轮没有自动连接此前用户的 Windows 地址。

## 检查和证据边界

```bash
bash tools/check-macos-identity.sh
bash tools/check-identity-launcher.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-identity-launcher.sh
```

- `IdentityTests.cpp` 覆盖接受/拒绝语法、精确材料、buffer/读取/UUID/哈希失败和输出清零。`sha256-vectors.txt` 是以独立 Python hashlib.sha256 预先计算的两个合成 UUID 固定向量；测试运行不会用待测实现更新预期值，完整材料 hex 也固定对照，无实际设备原值。
- `IdentityC11.c` 真正按 C11 编译后链接提供器，验证 capacity/68 字节/无额外 NUL 和实际读取格式，公开输出仅 PASS，不显示值。
- `IdentityProcesses.cpp` 两个独立子进程分别调用实际提供器，原始 token 仅经本机私有 pipe 比较，公开输出 equal=true、format_valid=true；第二个进程只改变 USER/HOSTNAME 进程环境，不改系统设置。子进程五秒、父测试十五秒截止。它是离线检查，不联网，不以打印 UUID/token 作验证。
- `RealLauncherTests.py` 在自建回环、系统分配端口测试实际提供器的重复启动 token 一致、真实 DEV 名称、指定目标/静默/无关来源/回应后取消和报告。仅打印比较结果；含 token 的原始日志和报告留本机 build，错误断言也不公开值。这些是回环开发检查，不是 Windows 两次配对观察。
- 原工具链/Swift、portable/C11、固定 TEST UDP/launcher 及适用 ASan/UBSan 仍需通过；脚本顺序执行，避免重用编译目录冲突。Mac CI 新增身份/真实开发入口检查，Windows CI 不编译 IOKit 代码，仍保留原回归。

新入口的 Finder/Terminal 直接工具操作仍受限制，本轮未绕过，也未预填用户 Windows 观察。两次真实 Windows 联系人稳定性和任何正式 Mac 产品功能仍待独立用户验收。操作卡见 `docs/real-machine-test.md` 的任务 5 段。
