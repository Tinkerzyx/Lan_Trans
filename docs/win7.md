# Win7 64 位原生版

`LanTrans-Win7-Setup-<版本>.exe` 是 Windows 7 SP1 x64 及以上系统可用的独立安装包，包含原生 Win32 界面和内置 C++ 通信引擎；启动、安装、卸载、通信和更新不依赖 .NET Framework 或额外的 VC 运行库。`LanTrans-Win7-<版本>.exe` 是便携版本，直接运行，不自动更新。目标设备还需要系统自带的 Windows 组件和必要系统更新；构建目标声明为 Windows 7，实际 Win7 环境需要单独验收。

界面提供联系人发现与固定设备标识、文本及 HTTP/HTTPS 链接、多个文件与文件夹、图片自动缓存及缩略图、点击预览与保存、滚轮缩放和放大后拖动、托盘驻留与气泡、基础设置、历史记录和自动更新。输入框支持 Enter 发送、Shift+Enter 换行、拖入文件和粘贴图片。普通附件直接在对应消息气泡中点击“保存附件”，完成后可“打开保存目录”；图片点击缩略图或“查看图片”。键盘选中消息后也可按 Enter 执行对应操作。

0.2.3 起界面使用自绘的圆角按钮、联系人头像和在线状态、按内容计算宽度的左右消息气泡，配色与现代版保持一致。输入区只负责发送，接收/预览操作放在对应消息内；附件列表仅在有待发送内容时显示。设置按个人与窗口、消息提醒、文件接收分组，提供键盘导航和按钮说明。保留原生 Win32/GDI+ 实现及系统文件选择器，不增加 .NET、WebView 或第三方界面运行库。

安装位置为 `%LOCALAPPDATA%\Programs\LanTrans-Win7`，桌面与开始菜单快捷方式叫 `LanTrans Win7`，卸载项也独立；同一台电脑仍只允许一个 LanTrans 实例运行。Win7 版数据保存在 `%LOCALAPPDATA%\LanTrans\win7`，独立于现代版历史，卸载程序保留该数据和已接收文件。两种界面复用同一 C++ 核心和通信协议，设备身份仍属于机器，而不是程序副本。

0.2.2 起安装时为当前用户添加登录自启动，自动启动到托盘。现代版和 Win7 版共享一个 `LanTrans` 自启动项，最后安装的版本接管；卸载不会删除另一版已经接管的项。便携程序不注册自启动。

安装版后台使用独立的 `lan_win7_latest.xml` 更新配置与 `lan_LanTrans-Win7-<版本>.exe`，不会从现代版更新通道下载 .NET 程序。配置及文件经过固定公钥 RSA-SHA256 签名、来源、版本和哈希校验。等待输入草稿、消息或附件传输完成后退出，更新助手备份并切换；新版引擎成功启动后确认，失败或中断时恢复旧版。检查网络失败不会阻止使用局域网通信；Win7 上 HTTPS 是否可用取决于系统 TLS 和证书状态。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\win7\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\win7-bridge.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\win7-client.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\win7-ui.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\win7-install.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\win7-update.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\win7-transactions.ps1
python .\tests\win7_image_pair.py
```

双端图片测试依赖 `tests/image-pair.ps1` 生成独立机器标识的测试引擎。发布时将构建产物按版本复制到 `dist`，运行 `win7/sign-release.ps1`、`win7/publish.ps1`、`tests/win7-online.ps1`。公钥与现代版相同，使用已有发布账户私钥签名，但更新配置、下载文件和安装目录互不混用。

0.2.4 修复 Enter 发送时系统字符消息额外插入换行的问题，保留 Shift+Enter 主动换行。消息上方显示本地时间，下方单独显示送达或接收状态；左下角分行显示本机名称和端口准备情况。设置中的文本框和下拉菜单使用统一圆角边框、内边距及绿色焦点/选中状态，保留系统键盘导航。
