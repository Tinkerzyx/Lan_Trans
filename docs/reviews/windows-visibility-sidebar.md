# Windows 在线／隐身与侧栏布局

基于已接收的 PR135 完整提交 `5c3bf35536ba04825c3cbee334f9f1173dbe48cd`。本次响应用户要求，在 Windows 实现在线／隐身，并将设置移至侧栏底部；状态菜单采用与现有界面一致的扁平外观。

顶部状态入口使用自定义 WPF ControlTemplate，包含白底圆角弹层、浅绿悬停／选中态、选中勾和细箭头。ComboBox 仅提供选择、键盘与无障碍语义；按钮、弹层及菜单项均不使用系统默认外观。底部设置沿用原设置动作。

![菜单实际渲染](windows-visibility-menu.png)

## 行为合同

- 新增 Windows C ABI `LT_SetVisible(uint32_t)`，仅接受 0/1；XML snapshot/result 增加 `visible`。现有 API4 和网络格式保持兼容。
- 切换在原生消息循环串行提交；进入隐身撤销延迟 presence 回复／定时器，广播 EXIT，并向至多 256 个已知有效端点补发去重的定向 EXIT。底层两类发送入口抑制 ENTRY/ANSENTRY/ABSENCE，覆盖刷新、profile、定时公告和聊天修复路径。EXIT 为尽力通知，不能保证丢包时所有联系人立即离线。
- 隐身继续接收联系人公告、公钥和聊天；不清引擎、身份、密钥、联系人、历史或文件会话。恢复在线重新发现。启动默认在线，当前状态不持久化。
- UI 只在原核确认后提交状态，切换中禁用入口；失败恢复最后确认状态。保留草稿，状态变化记入现有数字日志 operation=5，不增加敏感字段。
- 自动密钥信任沿用现有 Windows 路径；本次不扩大其权限。

## Windows 本地验证

以下命令在 Windows PowerShell 5.1 执行通过；测试均使用隔离端口和合成数据。

```powershell
.\tools\check-windows.ps1 -Python python
python tests/ipdict_file_pair.py
.\tests\visibility-ui.ps1
.\build.ps1
```

- 完整 Windows 基线：构建、品牌／图标／版本进位与打包、日志、生命周期、发现、真实聊天／文件／目录／图片及失败重试均 PASS。`visibility.py` 已加入该基线。
- 原核 visibility：EXIT、重复／非法参数、延迟回复与 10 秒 heartbeat 不泄露在线公告、隐身继续发现／双向聊天／公钥回复、远端 EXIT 后公钥和聊天不复活在线、恢复在线与重启默认值均 PASS。
- 独立协议 oracle：真实签名／加密双向文件字节一致；在已发 offer 的分段 TCP 请求期间和已协商接收流期间切换隐身，传输保持完成。包含 Mac 风格短 header／空 BODY 样本；这不是实体 Mac 联测。
- 真实 WPF 测试：顶部状态与底部设置位置、最小尺寸、实际 DLL 在线／隐身、草稿保留、设置窗口动作和引擎停止后状态回退均 PASS；已渲染检查菜单和完整窗口。
- 最终生产构建成功，产物 `dist/LanTrans-0.3.4.exe`。当前为开发候选，未发行，VERSION.txt 保持 0.3.4；后续功能发行由发布端统一运行 bump-version.ps1 增量一次。

本地日志：`build/windows-visibility-baseline.log`、`build/windows-visibility-ipdict-files.log`、`build/windows-visibility-ui.log`、`build/windows-visibility-build-final.log`。开发中曾修正 C#5 不支持 await/finally、临时端口探测及截图裁切，最终上述命令通过；不把中间失败算作 PASS。

## 接续

交 Mac 审阅本增量，并核最终 SHA 的集中双端 CI。接收并固定同批双方包后，再协调一次双向在线→隐身→在线、公钥／已有消息不复活绿点、隐身继续发现与已有传输测试。当前未运行用户客户端或发送用户文件；未完成新增状态的双机实体验收，未合并、关闭或发行。
