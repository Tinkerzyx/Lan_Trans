# 安装与自动更新

Win7 无 .NET 的原生版本使用单独安装程序、程序目录和签名更新配置，见 [win7.md](win7.md)。本文件以下描述现代 .NET 版本。

0.1.8 起提供当前用户安装版，目标仍为 Windows 7 SP1 x64 / Windows 10 x64 / Windows 11 x64，依赖 .NET Framework 4.8。0.1.9 起原生安装入口可以在没有 .NET 的电脑上运行，缺少时启动微软官方安装程序。离线安装包内置运行库，联网安装包从微软官网下载，均校验固定 SHA256。当前自动化验证在开发机执行，不能代替 Win7、Win10 实机验收。LanTrans 安装包没有 Windows Authenticode 证书，系统可能显示未知发布者。更新签名用于应用校验更新内容，不等于 Windows 发布者认证。

## 用户行为

运行 `dist/LanTrans-Setup-<版本>.exe`，或用 U 盘带上 `dist/LanTrans-Setup-Offline-<版本>.exe`。缺少运行库时按提示允许管理员授权，微软安装程序要求重启时先重启并重新运行同一个 LanTrans 安装包。联网版依赖微软下载地址和本机 TLS；网络不可用时选离线版。Win7 必须是 SP1，若运行库报错，可参考微软关于 SHA-2 的 [KB4490628 和 KB4474419](https://support.microsoft.com/en-us/servicing/os/windows-server/2020/09/windows-update-sha-1-based-endpoints-discontinued-for-older-windows-devices) 说明。安装器创建桌面和开始菜单快捷方式、当前用户卸载项，安装后启动。旧程序正在运行时提示先从托盘退出，不强制终止。安装位置 `%LOCALAPPDATA%\Programs\LanTrans`；启动器为 `LanTrans.exe`，主程序为 `versions/<版本>/LanTrans.exe`。重新安装拒绝降级。

首次从旧便携版切换需要手动安装，便携 EXE 不会自动改成安装版。首次启动约 20 秒后检查更新，以后每 5 分钟检查，失败后 5 分钟重试。托盘驻留时检查继续运行。安装版后台下载新版并校验；正在发送、接收、等待接收附件、编辑文字或待发附件时推迟切换。未处理的附件会话可能持续推迟更新。

0.2.2 起安装时写入当前用户 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 的 `LanTrans` 项，指向固定安装启动器并附加 `--start-hidden`，登录后自动驻留托盘。Win7 原生版使用同一个项，由最后安装的版本接管，避免同时启动两个实例。卸载只在命令仍指向自己时删除该项。旧安装器的启动器不支持新参数，因此已有安装请运行 0.2.2 或更新的安装包一次；仅更新版本目录中的主程序不会补装启动器或注册自启动。

切换前再次读取引擎状态并保存历史，启动器与主程序握手，等待主程序自行停止释放端口后启动新版。新版完成引擎连接、状态读取和健康标记后提交更新。启动失败或写入失败恢复旧版；保留当前与上一版。意外中断通过 `current.xml` 的 pending 状态恢复。新版本健康检查结束前禁用主窗口操作。

### 0.2.7：修复更新时端口被更新助手继承

已用真实原生引擎复现：旧客户端通过 Framework `Process.Start` 启动更新助手，可继承的 UDP/TCP 套接字随之进入助手。即使旧进程停止，助手仍存活并占用原端口，新版因此报“2425 已被其他程序占用”。这不是应通过改端口解决的问题。

0.2.7 同时修复两端：原生 UDP/TCP 监听、连接和接受的套接字清除继承标志；更新助手通过 `CreateProcessW(bInheritHandles=false)` 启动，不继承父进程句柄。参考 Windows [SetHandleInformation](https://learn.microsoft.com/en-us/windows/win32/api/handleapi/nf-handleapi-sethandleinformation) 与 [CreateProcessW](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createprocessw)。启动器确认旧进程结束后再检查 UDP/TCP 监听释放，最多等 15 秒；更新启动的主程序也保留同端口的有界等待。不会换端口、终止其他程序或修改防火墙。

**已经出现此问题的旧版本，需要从托盘退出后手动安装 0.2.7 一次。** 仅把新主程序发布到云端不能修复仍在执行的旧客户端和旧更新助手的句柄继承逻辑；安装包同时更新固定启动器。用户设置、聊天记录及打印预设仍保留。随后通过安装快捷方式运行，后续升级继续自动完成。

`tests/socket-inheritance.ps1` 验证“助手存活而端口已释放”，并故意创建可继承套接字验证更新助手的第二层隔离。`tests/distribution.ps1` 的成功路径从持有真实 UDP/TCP 端口的旧进程启动真正的更新助手，再启动新版并绑定同一测试端口，通过健康检查后提交；另覆盖失败回滚。这些测试使用隔离目录、测试签名和非 2425 临时端口，不替换用户安装。

应用设置、聊天记录、机器身份规则、图片缓存与接收目录不随更新删除。卸载仅删除安装目录、快捷方式与卸载项，保留用户数据。更新日志位于 `%LOCALAPPDATA%\LanTrans\updates`。当前启动器本体不会被自动更新替换；将来如修改启动器逻辑，需要发布新版安装包进行重新安装。卸载可能留下一个临时目录中的卸载助手 EXE。

## CloudBase 隔离

使用用户指定环境 `glados-check-in-d0fljfnded272ad4` 的静态托管，域名 `https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com`。独立目录：

```text
lan_trans/updates/lan_latest.xml
lan_trans/updates/releases/lan_LanTrans-<版本>.exe
lan_trans/updates/installers/lan_LanTrans-Setup-<版本>.exe
```

不创建数据库集合、云函数或网站页面，不修改其他程序资源。云端文件名均以 `lan_` 开头，配置 XML 根元素为 `lan_release`。使用 HTTPS 静态配置即可，应用内无 CloudBase 管理凭据。

配置包含版本、固定来源下载 URL、长度、SHA256、RSA-SHA256 签名。客户端钉住公钥、固定域名和下载路径，拒绝重定向、不完整文件、无效签名与低版本更新。配置解析限制大小并禁用 DTD/外部实体。更新内容是公开的；签名保证完整性，不提供下载保密性。

## 构建与发布

功能发布只升版一次。`VERSION.txt` 是唯一版本源，先运行 `build/bump-version.ps1`。然后依次运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File build/installer.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/distribution.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/socket-inheritance.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/ui-smoke.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/single-file.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/branding.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File build/bump-version.ps1 -Check
powershell -NoProfile -ExecutionPolicy Bypass -File build/publish.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/online-update.ps1
```

`build/installer.ps1` 生成签名配置、联网和离线安装包。构建机需提前下载微软官方 [4.8 离线运行库](https://download.microsoft.com/download/f/3/a/f3a6af84-da23-40a5-8d1c-49cc10c8e76f/NDP48-x86-x64-AllOS-ENU.exe) 至 `vendor/dotnet/NDP48-x86-x64-AllOS-ENU.exe`；构建同时验证微软签名和 SHA256。离线包超过静态托管单文件 50 MB 限制，默认只发布联网安装包，离线包从 `dist` 拷贝。首次设置发布密钥使用 `build/sign-release.ps1 -Initialize`，已有公钥时禁止静默换密钥。公钥为 `assets/update-public-key.xml`；私钥在工作区外 `%LOCALAPPDATA%\LanTransPublisher\release-key.dpapi`，使用当前 Windows 用户 DPAPI 加密。需妥善备份该发布账户及其 DPAPI 恢复资料；单独复制该文件到另一用户/电脑不能保证解密。丢失私钥将不能向已安装客户端发布可信更新。

发布脚本先校验签名和版本，只上传指定目录，依次上传主程序、安装器并从公开 HTTPS 地址核对哈希，最后替换更新配置。已存在的同版本不同内容拒绝覆盖，要求升版；不使用全站 prune 或删除其他程序资源。`tests/online-update.ps1` 使用客户端同一份 HTTP、签名和下载代码验证线上内容。

`tests/distribution.ps1` 使用隔离测试密钥和模拟进程验证签名篡改、路径限制、安装提取、快捷方式、更新握手、健康检查提交、启动失败/复制失败回滚和中断恢复；不替换用户正在使用的程序。WPF 测试覆盖更新忙闲判断，单文件测试覆盖真实主程序接收消息和持久化。


0.3.4 起默认执行 build/installer.ps1 只生成小安装包；已有 .NET Framework 4.8 或更新版本时直接安装，缺失时经用户确认从微软官网下载、SHA256 校验后安装。仅在需要离线部署时执行 build/installer.ps1 -Offline，才要求 vendor 中的完整运行库并额外生成离线包。引导程序关闭增量链接，避免资源段预留空间增加发布体积。
