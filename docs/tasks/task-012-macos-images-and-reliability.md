# 任务 12：连续文件传输收口与图片消息

状态：**Mac 实现与本地验证完成，交 Windows 审阅；未归档，真实 JSON 接收闪退与两机 GUI 验收仍待解决。** 任务12A/B/C/D已接收，当前只执行 [任务12E：一次JSON定向复测](task-012e-json-gui-retest.md)，后续复测/验收见 [三个收口阶段](../task-012-closeout.md)，尚未派发的实机步骤不自动执行。

## 原始派发要求（历史验收依据）

以下实现要求已按文末回传交付，保留作审阅依据；不要求重复开发，也不构成对设备、网络或数据的额外授权。先读取 AGENTS.md、handoff.md 的相关记录、macos-app.md、file-transfer.md 和本任务。任务 11 的原实现 bcda1ac / 回执 19ad7fe 已完成 Windows 源码审阅、原 CI 独立查验、MSVC/C11 和真实 Windows 加密文件基线检查；图形单文件功能有条件接收，下面的连续传输问题及实体双机仍未验收。不要把已有合成对端测试写成真实 Windows/Mac GUI 已通过。

## 先修：授权序号不能错误地跨文件绑定

Windows 审阅发现：MacFiles::save 每次用 randomPacket 生成 TCP 请求号；FileWire::LT_FGrantEnd 却保留 last_replay，下一份 offer 的 LT_FGrantAuthorize 要求请求号继续高于上一份。这会拒绝不同 offer 的合法较小请求，Mac/Mac 连续传输可以触发；Windows 重启后请求号变化也可能受影响。现有 FilePeerTests 的 seq 一直递增，绕过了这个组合，WireTests 还把跨 offer 保留高水位写成了预期。

先增加可复现回归，再修正协议状态：防重放必须绑定正确的 peer/key、generation、offer、FI 和一次消费，不能要求不同 offer 的随机请求号全局递增。对照真实 Windows share.cpp 的 lastPkt 是每份分享/每对端的状态。新 offer 标识在本会话中不能复用已结束的标识；不要为通过测试取消签名、时限、目标身份或同一授权只能消费一次的检查。

必须覆盖：A 请求号大、B 请求号小，两份不同 offer 都成功；A 的旧请求不能取 B；同一 offer 重放/错 FI/错身份仍拒绝；连续至少 20 次交替双向，包含空文件、取消后重发、对端重启后新 offer、断开重连。测试使用固定大小关系，不依赖随机碰巧下降。共享/C11 和实际 Swift session/TCP 两层均验证。同步修正 FileWire.h、file-transfer.md 与不再正确的旧测试预期。

## 本轮新增界面功能：真正的图片消息与安全预览

1. 同一窗口提供清楚的图片发送入口，支持 PNG/JPEG/GIF/BMP，沿用原文件通道/加密/信任/保存/取消。图片意图必须使用 Windows 已有协议：FILE 中 FA 为普通文件低位 1，加 ImageAttribute=0x01000000；不是 IPMSG_FILE_CLIPBOARD，也不是命令/EC 的同值位。Windows 依据已验签图片位、扩展名和尺寸区分图片，普通 `.png` 文件仍是普通附件。
2. Windows 输入已就绪：core/EngineService.cpp 的 SendImage/IsImage、tests/image_pair.py 的实际双引擎测试、tests/protocol/file-offer-reference 的 image 样本。图片专用上限为 **50 MiB**，与普通文件容量分开；0 字节/非法类型/超限明确拒绝。不要改 Windows 生产协议来适配 Mac。
3. 收到图片先显示名称/大小/接收或拒绝，用户明确保存后可在会话中显示缩略图/预览；首版不自动下载远端图片、不要求磁盘历史。发送方可预览本人所选图片。发送/接收标签仍区分“已发送”和“已保存”，不能因图片出现就声称对方已落盘。
4. 用系统 ImageIO/AppKit，在后台按目标尺寸生成缩略图；定义像素/尺寸/并发/缓存上限，GIF 首帧即可。损坏文件、伪装扩展名、巨大解码尺寸、取消/断开/旧 generation 的迟到解码不能冻结窗口或复活旧会话。不能为预览整张超大图无界解码，不能打开远端 URL 或自动执行外部应用。
5. 所有临时文件/预览缓存都保持所有权和资源上限，不写路径/名称/正文到诊断。保持普通文件原始字节、重名保护和 `.part` 清理；图片接收仍校验尺寸/身份。协议原 CTR 无内容 MAC 的事实保持，不宣称已验签图片内容。

## 真机协作与回传

Windows 已准备当前 GUI 开发构建及五份合成样本，用户入口为 tools/Start-Windows-Gui-Test.cmd；它显示实际 IPv4/本机公钥指纹并启动明确的测试构建，遇旧实例要求用户从托盘退出，不强制结束程序。样本位于 build/gui-acceptance/send-to-mac，预期 hash 在 expected-files.json。Windows 端无需等待 Mac 新输入才能准备。

Mac 更新普通 app 和纯界面操作卡。先用现有文字/文件界面组织用户的 Windows/Mac 双向测试，记录实体来源和每项实际结果：文字、17 字节、空文件、中文名称、1 MiB、连续三次、取消、双方新 offer；图片完成后再补图片专用消息往返。用户尚未操作时明确标“待真机”，不要假填，也不要停止可独立完成的修复和图片开发。不要要求用户编译或在 Mac 输入开发命令。

原全部回归、真正 C11、Swift 模型/实际桥接、合成 TCP、正常包和适用 sanitizer 保持通过；补图片位/普通文件区别、非法图片/解码限制/迟到事件与上述确定性连续传输用例。解析/授权相关修改请整理成命名清楚的多行代码，方便两端持续审阅。

完成后回报实现 SHA、精确原 CI、app/zip、实际窗口观察/截图、命令退出码、图片与文件测试结果、上限和未测项。继续使用现有 CLT/系统库，不先装完整 Xcode/第三方运行库；不是正式发布，不升开发版版本。自动发现的联系人列表、目录树、拖放/多文件、磁盘历史、睡眠/换网长期和正式分发留后续独立项；打印最后。

## Mac 完成回传（2026-11-29，America/Los_Angeles）

实现e1f0eab5ae0da409d8f850a03a9053fe3b6ad54a，原[双平台CI 46290705658](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46290705658)精确head、两项job与所有步骤success。本机原回归、真正C11、实际Swift/TCP、20组双向连续、图片四格式与限制、ASan/UBSan、普通app/zip及原生合成窗口观察通过；资源上限/命令/截图/产物与未测项详见handoff文末和macos-app.md。

交Windows Agent审阅，尚未验收归档。用户报告Mac发送约0.9KB JSON使Windows接收端闪退；真实DLL的合成文件兼容性回归通过，但未复现/修复真实WPF崩溃。Windows Agent当前按12E协调一次合成JSON定向复测；必要诊断及完整GUI矩阵后续安排，不能用自动检查成功覆盖真实失败。Mac本步无需用户编译或终端操作。
