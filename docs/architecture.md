# LanTrans 架构与源码入口

## 单进程运行模型

```text
LanTrans.exe（唯一应用进程）
  WPF 界面                app/Program.cs + MainWindow.xaml
      ↓ 语义明确的异步方法
  NativeEngine SDK        app/NativeEngine.cs
      ↓ LoadLibraryEx(校验缓存绝对路径) / GetProcAddress / C ABI
  %LOCALAPPDATA%/LanTrans/runtime/<SHA256>/LanTrans.Engine.dll
    Runtime               core/Runtime.cpp
      ↓ 引擎线程与操作调度
    EngineService         core/EngineService.cpp
      ↓ 发现、消息、附件与状态
    原协议源码模块
      MsgMng / SendMsg / SendMng / ShareMng / TRecvDlg
      ↓ UDP / TCP
    局域网中的其他设备
```

`core/LanTrans.Engine.vcxproj` 是我们自己的原生库工程，直接编译上游 C++ 源码，排除上游 `src/ipmsg.cpp` 及 WinMain 启动入口。TLib 和 SQLite 静态链接。界面和库之间没有命名管道、HTTP 或独立程序命令行控制。

## 责任分层

| 责任 | 源码 |
| --- | --- |
| 原生库构建与源码选择 | core/LanTrans.Engine.vcxproj |
| 公开 C ABI | core/EngineApi.h |
| 启停、线程、编码转换、异常边界、返回内存 | core/Runtime.cpp |
| 联系人、发送、附件接收与取消、会话快照 | core/EngineService.cpp |
| .NET 封送、异步调用与资源释放 | app/NativeEngine.cs |
| 单文件引擎提取、校验、并发协调与内嵌文档 | app/RuntimeAssets.cs |
| 引擎压缩与编译资源清单 | build/resources.ps1 |
| 界面、通知、本机历史 | app/Program.cs |
| 自有用户设置与默认通知策略 | app/Preferences.cs |
| HTTP/HTTPS 链接识别与可复制正文 | app/MessageText.cs |
| 图片缓存、格式与容量校验、原图保存 | app/ImageStore.cs |
| 图片消息接收调度、缩略图与独立预览 | app/ImageMessages.cs |
| 原生配置读取白名单 | core/SettingsRegistry.h |
| 机器身份采集、规范化、哈希与协议标识 | core/DeviceIdentity.cpp |
| 嵌入 EXE 的布局样式 | app/MainWindow.xaml |
| 直接调用 DLL 的独立协议测试 | tests/integration.py |
| 启停、并发、活动传输、端口释放与持久化测试 | tests/lifecycle.py |

## API 合同

C ABI 使用 __cdecl，文本输入为 UTF-16，返回 UTF-8 XML。当前 API 为第 4 版，启动返回 api=4，SDK 拒绝混用旧 DLL。每次调用返回的内存都必须通过同一库的 LT_Free 释放，包括错误结果。错误返回 `<result ok="0" error="..."/>`，C++ 异常不会跨越公开 ABI。SDK 只从校验后的本机缓存绝对路径加载 DLL，再通过模块句柄解析函数指针，避免按名称搜索到 EXE 旁的旧 DLL。委托显式指定 __cdecl、UTF-16 及附件数组封送。只维护当前同版实例，不以第三方或旧版客户端兼容为目标。

图片消息通过自己的 `LT_SendImage(peerId, path)` 提交，每条只允许一个不超过 50 MB 的 PNG/JPEG/GIF/BMP 普通文件。文件属性扩展位 `0x01000000` 表示图片意图，不改变文件模式、TCP 传输或消息加密路径。快照暴露 `kind=image` 与 `imageSize`；标记、类型、大小和设备标识不符合要求时仍作为普通附件，不自动接收。发送方先缓存原图，收件方串行下载到每条消息独立的随机目录；下载完整且 WIC 解码校验通过后才显示缩略图。缓存上限 256 MB，像素上限 4000 万，预览限边 2048，GIF 只显示第一帧。不调用外部图片程序、不加载远程图片或 SVG。缓存引用由本地历史 XML 保存，不相信远端给出的本地路径，普通文件仍手动接收。现代版记录“文件”入口的显式选择，普通发送不套用图片大小与格式检查。机器标识不是认证机制，这些限额不能替代可信局域网或发送方认证。

`tests/image-pair.ps1` 额外构建仅供测试的固定设备身份引擎，生产引擎仍只读取实际机器身份，没有运行时身份覆盖开关。两个真实引擎通过实际的加密消息和 TCP 双向收发图片，再使用真实 WPF 接收宿主验证混合发送时两张图片自动缓存、会话缩略图、独立预览及原字节保存，普通文件保持手动接收。这样不会仅凭发送方的本地预览或人工拼出的接收报文判断接收端功能完成。

## 单文件部署

dist/LanTrans-<版本>.exe 包含 XAML、GZip 压缩的引擎和说明 / 许可证文档，不需要旁置 config、runtime 或 docs，不为单个 EXE 创建版本子目录。CLR 使用 EXE 的 v4 运行时元数据启动，程序检查注册表中的 .NET Framework Release >= 528040，缺少 4.8 时提示安装；无 .NET 4 运行时的系统仍需先安装运行环境。

RuntimeAssets 解压内置引擎到内存，按 SHA256 建立用户本地 runtime 缓存目录。命名互斥锁协调同一会话中的实例，临时文件和原子替换避免加载不完整文件；每次提取检查完整哈希，缺失 / 损坏即修复。并发会话的首次创建冲突再次校验目标。DLL 在宿主生命周期内保持加载，不启动或释放另一个 EXE；程序目录可只读。文档通过资源流直接显示在“关于与开源许可”，不用写出到旁置目录。

缓存校验用于完整性与版本隔离，不是抵御已控制当前 Windows 用户账户的攻击者的安全边界。单文件交付仍会在用户目录保存缓存、设置、历史；不要求零磁盘写入。Win7 SP1 / Win10 的最终兼容性仍需目标系统验证。

| 接口 | 行为 |
| --- | --- |
| LT_Start(port) | 初始化引擎线程、窗口、监听及队列恢复；返回就绪、端口和宿主 PID |
| LT_Stop() | 取消活动传输、保存状态、关闭 socket / 内部窗口，等待线程退出；可重复调用 |
| LT_GetSnapshot() | 联系人、消息实际状态、传输字节、宿主 PID、已处理包计数 |
| LT_Refresh / LT_Discover | 广播刷新或指定 IP 与端口发现 |
| LT_SendMessage(peer, body, paths, count) | 校验消息与附件、协商加密、注册共享和发送队列；没有封装参数 |
| LT_ReceiveFiles | 校验保存目录与同名项目后启动接收 |
| LT_CancelTransfer | 取消本机接收 |
| LT_SetProfile(name) | 设置显示名称并广播；持久化由自有设置文件负责 |

正式 EXE 通过固定的 Global\\LanTrans.SingleMachine 命名互斥锁限制整台电脑只能运行一个实例，不以端口 / 用户会话 / 程序路径作为实例键；其他用户无权打开已有锁时同样视为已运行。锁在端口检查之前取得，不会因现有实例暂时未监听而再启动。默认端口为 2425，占用即提示并停止，不再自动改端口；开发诊断 --port 不绕过单实例锁。底层 C ABI 仍支持单进程反复启停及测试宿主隔离运行，不作为正式产品的多开入口。

公共 API 串行调度到引擎线程，与 socket 事件及队列处理保持同一线程。SDK 在线程池执行原生调用，WPF 线程不解析网络协议。界面目前每 900ms 读取快照；XML 是内存返回格式。

## 发送和接收

发送时，服务层检查联系人、附件路径、数量和协议容量，创建 SendMsg，依据对方能力设置加密选项，注册 ShareMng 附件并提交 SendMng。原模块负责公钥协商、加密签名、发送、重试、回执和离线持久化。提交成功与已送达是不同状态。

接收时，原模块完成解析和解密，服务层记录会话。界面用消息 ID 和目标目录直接调用接收 API，服务层校验并启动原接收流程，完成事件和传输字节返回快照。可以直接取消活动接收。文件与文件夹可混合批量传输，没有自动接收或执行文件的入口。

停止时，先终止活动接收和发送，再保存共享、联系人及配置，关闭内部窗口、socket 和密码学上下文，释放管理对象并等待引擎线程退出。旧内存会话清空，待发队列由原注册表持久化存储保留，启动时重建。

## 生命周期适配修复

- 原正常退出直接结束进程，现释放资源并返回宿主。
- 移除引擎初始化改变整个进程工作目录、安装全局异常处理器的行为。
- TLib 的 COM 初始化按线程配对，支持重新创建引擎线程。
- Addr 赋值为空地址时清空旧地址，防止重启后监听范围变成上次的网卡地址。
- 每个端口独立读取配置，避免读取其他端口的联系人而使队列恢复失败。
- UDP / TCP 绑定失败返回 API 错误，不强制结束宿主；停止会等待传输线程退出。

## 当前边界

已将原实现集成为受本应用控制的原生引擎，但尚未把全部上游代码改成纯无界面协议库。TMainWin 仍承担部分业务管理和 socket 事件；TRecvDlg 及隐藏窗口仍被文件接收使用。上游设置等源码与资源仍可能因内部依赖参与编译，但公开 API 和界面都已移除高级设置、离开模式与封装消息操作；原生菜单 / 设置消息入口被阻断，不再打开旧设置窗口。

## 自有设置与限制策略

app/Preferences.cs 管理 settings.xml：显示名称、关闭是否收起托盘、新消息提醒、提醒方式、传输结果提醒、摘要、系统声音、默认接收目录、每次选择目录。缺失文件使用安全默认值；损坏文件由界面提示并回退默认值，保存采用临时文件替换。设置窗口为自己的 WPF 控件，底部固定保存 / 取消按钮。

core/SettingsRegistry.h 在原 Cfg 默认初始化后按白名单读取注册表：仅允许 HostInfo2（联系人和公钥）、Crypt、Crypt2（本机密钥）子键，不加载原界面、远程命令、Master、快捷键、自动下载、转发和更新选项，不转换旧 HostInfo。原队列仍由 SendMng 的独立持久化流程读取。主窗口初始化进一步固定功能策略：网络收发开启，离线补发开启，其余多余功能关闭。原版日志关闭，聊天记录由 history.xml 管理。

原菜单命令与全局快捷键处理、原设置消息、远程命令消息及识别、旧本地命令 IPC、自动更新定时检查 / 下载 / 安装路径均禁用，也不再放宽窗口消息的 UAC 过滤。转发使用上游的 DISALBE_HOOK 编译开关关闭。配置策略测试会预先写入相反的旧选项，确认有效策略保持关闭且 TCP 仍可用。

旧的 -LT-<port> 主机名和公钥摘要身份已被机器身份取代，详见下节。

## 机器身份和发现可靠性

DeviceIdentity 从 HKLM 64 位视图读取 Windows MachineGuid，读取 SMBIOS Type 1 的系统 UUID；先规范化再进行带域分隔的 SHA256。原始值不广播。协议用户名为 LT3-<64位小写十六进制>，主机名仍可用于显示，不再加端口后缀；不将通信公钥摘要追加到这个用户名。固件无有效 UUID 时仅用有效 MachineGuid；无有效 MachineGuid 报错，绝不回退随机安装 ID 或公共默认标识。标识跨 IP、网卡、用户名、显示名、端口、EXE 位置和进程不变，但 Windows 重装 / 固件身份变化可能使它变化；完全克隆两种身份的系统必须先去重。这不是抗冒充的认证机制。

IsSameHost 和 THosts 的名称索引对 LT3 身份按完整设备标识比较，忽略可变主机名；EngineService 的所有消息 / 联系人 ID 转为 device-<完整hash>。名字与 IP 都不作为合并历史的依据。直接发现包更新原设备地址与端口，取消上游七秒内跳过地址更新的策略；迟到的旧地址退出消息不能把新地址的设备置离线。本机及同机其他测试端口不会作为远端联系人显示。未升级的对端不在新版 UI 显示。

EngineService 的原生一秒定时器负责在线租期和发现，不依赖 UI 轮询：首次约 1.5 秒再发现，随后约十秒重建网卡 / 广播列表，向广播和已知端点发送 BR_ENTRY，并重试本次运行手动添加的端点。已知定向探测数量限 256。接收 ANSENTRY 时每设备最多十秒一次反向挑战，BR_NOTIFY 也发直接 ANSENTRY，避免只收到资料通知时形成单向名单。手动刷新直接执行，不受原 EntryHost 的节流窗口阻断。仅收到数据续租，45 秒无包或合法退出则离线。使用可用接口的子网广播加有限广播，不要求 IPv4 接口注册 DNS；不会扫描整个局域网 IP 范围。防火墙 / AP 隔离 / VLAN 阻断仍需用户排查，软件不修改防火墙规则。

MsgMng 的初始包序号增加随机起点，降低重启后同秒序号重复的概率。当前历史 schema 为 machine-v1；升级时把不带该 schema 的原始 XML 完整复制到独立归档后创建新会话，不猜测旧身份归属，不改写成其他机器的历史。原文件内容得到保留，用户可自行检查归档。

## 通知、链接与记录

新消息提醒只在未查看相应会话时触发；文件完成 / 失败提醒独立开关。默认气泡、不抢焦点、不显示摘要、不主动播放声音。气泡点击定位对应联系人并清除搜索过滤；弹窗模式恢复窗口并选择会话。托盘提示未读会话数。系统气泡由 Windows 管理，系统自身的声音、合并和展示时间还受系统设置影响。

MessageText 用只读 RichTextBox 和 Hyperlink 保留文本选择复制，只识别 HTTP/HTTPS。创建正文不会访问网络，RequestNavigate 再次校验协议后以 UseShellExecute=true 交给系统默认浏览器。file、UNC、javascript、FTP 和自定义协议不形成可执行链接，没有网页预览和自动文件打开。

清空记录将当前消息 ID 记入 history.xml 的隐藏集合，阻止内置快照下一轮重新填回已清空消息；不清空发送队列、不删除已接收文件、不终止传输。新消息继续正常入库。

## 验证范围

tests/instances.py 用两个原生测试宿主验证机器身份不依赖进程和端口，以及自我联系人排除；正式 EXE 仍只允许运行一个。tests/identity.ps1 验证机器身份组成规则和跨进程全局锁。tests/discovery.py 通过有不同完整设备标识的网络对端模拟初始丢包、单向发现、同名同 IP、改址改名、旧地址退出与在线超时。tests/settings_policy.py 验证限制策略；tests/UiSmoke.cs 额外验证按设备分别保存 / 展示历史、地址更新不丢选中会话、旧 XML 原样归档，及已有设置 / 链接 / 通知 / 附件交互。传统独立协议对端测试作为底层回归使用，不表示产品承担旧客户端兼容要求；新方案的双物理电脑实测仍待用户环境验收。

当前实测环境为 Win11 x64；Win7 / Win10 尚待实机验证。默认浏览器的实际系统关联、系统通知显示行为和跨电脑网络仍需目标环境验收。


0.3.4 的普通附件在后台递归统计逻辑字节数，拒绝无法读取的目录和重解析点，发送前重新核对大小。目录 FileInfo.Size 携带递归总大小，快照 totalBytes 对两端保持一致。发送进度按真实发送的文件内容字节累计（不计目录头）；接收进度取已落盘文件及当前文件读取字节，完成仍以落盘校验为准。统计后源目录变化可能导致实际大小不同，百分比在未完成前最多显示99.9%。


## Attachment icon metadata (Windows 0.4.0)
The local engine XML snapshot may include an optional <attachments> element with ordered <attachment name="..." type="file|folder" /> entries. The native FileInfo mode is authoritative for folders, including directories named with image extensions. The UI classifies regular file image extensions for presentation only; this does not change image transfer limits or file-vs-image sending semantics. Metadata is captured while an offer is live and preserved with the existing history XML after terminal updates and restart. Older snapshots/history without metadata fall back to image extension or ordinary file, never infer directories solely from missing extensions. This is additive local UI snapshot metadata, not an on-wire packet change or C ABI change.


## Attachment icon families (Windows 0.4.1)
Composer action buttons use ImageAdd, FileAdd and FolderAdd vector resources. Content cards and attachment type labels use the separate Image, File and Folder resources. Add marks are never part of message type icons. The folder action reuses the exact file action plus geometry, translated to the folder body center; the plain image resource restores the upper-right rounded outline. Both families provide matching SVG and WPF DrawingImage geometry.
