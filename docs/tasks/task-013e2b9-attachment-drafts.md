# 13E2B9 附件草稿列表与批次发送（本地候选）

用户要求参考 Windows 多文件／文件夹的发送前列表，可增加、删除并决定发送内容。已审 app/Program.cs 的 AddAttachments、AddFileAttachments、UpdateAttachments、Send：列表去重、移除／清空，发送时固定选中项目，普通附件和图片分路。Windows C# 界面不能直接用于 SwiftUI；Mac 沿用相同行为，发送仍复用已验证 OriginalCoreTransport.offerFile → LT_ICFileCommandInContext。

Mac 单路径原核接口保持，不改 wire、不伪造多附件单包。支持多选普通文件、多个文件夹、混合拖放，先入输入区列表而非立即发；显示文件名／类型／文件大小，可移除、清空。Enter／发送提交批次，逐项 offer，当前完成才发下一项；暂停不重发已提交项，失败／拒绝／取消停止自动推进且保留失败与未提交项。对端目前逐项接收，不能宣称与 Windows 单条多附件卡／一次保存全部完全等价。专用图片发送按钮仍走原图片路径，未纳入本批普通附件列表。

列表最多100项，同路径去重。添加时绑定当前 generation/peer/native context，异步拖入全部解析完成才添加；发送及每项推进重新核绑定。列表非空阻止换联系人，旧 context 失效暂停，不自动跨重连发送附件。目录不预先递归计算大小，避免 UI 遍历大树；原核发送时沿原授权／路径检查／目录枚举。

本地验证：build-macos-original-core-app.sh default、check-original-core-window.sh、PackageTests.py、diff --check通过。AttachmentDraftTests覆盖去重/移除、添加不发送、文件+文件夹顺序、暂停后不重发、失败保留、陈旧绑定拒绝；已加入 window 检查入口。完整原核集成 check-original-core-integration.sh 通过，含真实目录／四图格式加密流及 checked source 撤销恢复。日志 /tmp/attachment-drafts-final-window.log、/tmp/attachment-drafts-final-build.log、/tmp/attachment-drafts-integration.log。离线预览已查看，列表出现于输入框上方；未自动向用户电脑发送测试数据，新增多项交互实体未验收。

本分支 codex/task-013e2b9-attachment-drafts 基于 PR138 最终86bf6cb3273211e997ef06e9d55b5dbaf30e15bb。PR138旧批次CI46939086530已双端success，Windows人工审阅仍待；不得将其视为本批新代码云端通过。本批先提供本地预览，不移动PR138固定head或为小步再跑CI。
