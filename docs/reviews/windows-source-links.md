# Windows 源目录联接按内容传输

用户要求：按所选目录的实际可见内容传输，不按工程类型过滤，不自动排除 node_modules 或其他内容。有效联接正常跟随；真实循环停止并报错。

## 实现合同

- 新增 Windows 文件系统扫描器 `core/AttachmentSource.h`。跟随源文件／目录重解析入口，以目标卷序列号和文件 ID 判断当前祖先链是否重复。兄弟入口指向同一目标仍分别统计、分别发送，不能使用全局 visited 集合丢弃内容。
- `LT_InspectAttachment` 是 Windows 本地附加接口，复用同一扫描器供 WPF 异步统计，不占用原核 mutex。UI 不再把所有失败归为权限问题；显示具体路径与系统错误码或循环位置。仅合并正在进行的同路径扫描，不缓存失败或过期大小。
- 发送提交前重新扫描整个附件。真实循环和不可访问／断开的目标均拒绝整个 offer，不静默跳过。已有附件数、路径长度和协议限制保持，不承诺任意无限深度或文件系统快照一致性。
- 生产 `ShareMng` 和 TCP 目录生成器对重解析项读取目标元数据，保留所选入口名，以普通文件／目录 header 传内容。接收端得到普通内容，不创建链接。网络格式、接收端目标路径保护、身份与加密均保持。
- TCP 实际遍历也维护祖先身份链并保留目录句柄；统计后新增循环仍停止，不产生无限递归。目录枚举失败不冒称空目录成功。发送端具体错误沿现有 XML `transferError` 显示；不把路径加入默认数字诊断日志。
- 共享目标内容可能在不同入口位置重复出现，这是用户选定层级的结果。源目录仍是活动文件系统，不是原子快照；修改／锁定／断开等沿已有失败策略处理，不为继续传输而省略项目。

## 验证

新 `tests/source_links.py` 使用隔离端口、合成目录和两份真实 Windows 原核：三个兄弟 junction 指向工程外同一目标，双向加密传输与逐字节／总大小／目录结构核对；顶层所选 junction 保留入口名；接收目录不是 junction；祖先回环提交前拒绝；offer 后才引入回环的 TCP 中止并返回具体循环错误；断开的 junction 报路径／系统码并可在修复后重新统计。已接入 `tools/check-windows.ps1`，不发送用户目录。

命令（Windows PowerShell 5.1）：

```powershell
.\tools\check-windows.ps1 -Python python
.\tests\visibility-ui.ps1
```

初次新增测试使用了 Python 3.12 的 Path.is_junction，本机实际 Python 3.9 不支持；已改用 lstat 的 Windows 属性，重新执行通过。合成夹具保留于 build，便于失败时检查，不清理用户目录。

用户给定目录仅进行了本地只读扫描，跟随所有目标后大小统计成功；路径、联接目标和用户文件未纳入交付或上传。本轮未自动传送用户数据，也未替换正在运行的旧客户端。候选版本保持0.3.4；正式功能发行统一bump一次。

下一步：Mac 审阅源目录语义、Windows 已产生的普通目录流兼容性及最终双端 CI。Mac 当前自己的源联接策略不由本次 Windows 改动改变；若要求双端源策略一致，沿相同祖先检测合同另行实现并验证。接收后固定新包由用户测试，不将 Windows 双实例测试冒称实体 Mac 联测。

## Mac 审阅修正：发送后源失效的具体错误

针对 review6164152929，顶层 GetFileInfomationU8 失败及时保存系统错误，顶层 Resolve 异常保存原具体错误；打开文件／读取大小失败、提交后变更和路径过长也填入 sourceError，再沿正常失败终态交给现有 transferError。路径仅用于本机显示，不加入默认数字日志。share.cpp 首行既有尾空白已清理。

真实合成回归新增：offer 已生成后移走顶层 junction 目标、删除 junction 入口、独占锁定目录内子文件，均核双方失败及发送方具体入口名／系统码；恢复源后各自新 offer 正常完成、逐字节一致且没有残留错误。原兄弟目标、顶层 junction、预检循环、发送中新增循环、断链扫描测试保持。实际 `build.ps1`、`tests/build-peer.ps1` 和最终 `tests/source_links.py` 均 exit0，日志 build/source-links-fix-build.log、source-links-fix-peer.log、source-links-fix-tests.log。此前完整基线／WPF 结果仍对应初版，不冒称已在补丁后重跑全套；最终新 SHA 的双端 CI 另核。
