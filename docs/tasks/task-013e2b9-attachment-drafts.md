# 13E2B9 附件草稿列表与批次发送（集中上传候选）

用户要求参考 Windows 多文件／文件夹的发送前列表，可增加、删除并决定发送内容。已审 app/Program.cs 的 AddAttachments、AddFileAttachments、UpdateAttachments、Send：列表去重、移除／清空，发送时固定选中项目，普通附件和图片分路。Windows C# 界面不能直接用于 SwiftUI；Mac 沿用相同行为，发送仍复用已验证 OriginalCoreTransport.offerFile → LT_ICFileCommandInContext。

Mac 单路径原核接口保持，不改 wire、不伪造多附件单包。支持多选普通文件、多个文件夹、混合拖放，先入输入区列表而非立即发；显示文件名／类型／文件大小，可移除、清空。Enter／发送提交批次，逐项 offer，当前完成才发下一项；暂停不重发已提交项，失败／拒绝／取消停止自动推进且保留失败与未提交项。对端目前逐项接收，不能宣称与 Windows 单条多附件卡／一次保存全部完全等价。专用图片发送按钮仍走原图片路径，未纳入本批普通附件列表。

列表最多100项，同路径去重。添加时绑定当前 generation/peer/native context，异步拖入全部解析完成才添加；发送及每项推进重新核绑定。列表非空阻止换联系人，旧 context 失效暂停，不自动跨重连发送附件。目录不预先递归计算大小，避免 UI 遍历大树；原核发送时沿原授权／路径检查／目录枚举。

本地验证：build-macos-original-core-app.sh default、check-original-core-window.sh、PackageTests.py、diff --check通过。AttachmentDraftTests覆盖去重/移除、添加不发送、文件+文件夹顺序、暂停后不重发、失败保留、陈旧绑定拒绝；已加入 window 检查入口。完整原核集成 check-original-core-integration.sh 通过，含真实目录／四图格式加密流及 checked source 撤销恢复。日志 /tmp/attachment-drafts-final-window.log、/tmp/attachment-drafts-final-build.log、/tmp/attachment-drafts-integration.log。离线预览已查看，列表出现于输入框上方；未自动向用户电脑发送测试数据，新增多项交互实体未验收。

本分支 codex/task-013e2b9-attachment-drafts 基于 PR138 最终86bf6cb3273211e997ef06e9d55b5dbaf30e15bb。PR138旧批次CI46939086530已双端success，Windows人工审阅仍待；不得将其视为本批新代码云端通过。本批先提供本地预览，不移动PR138固定head或为小步再跑CI。


## 本轮上传与接续（2026-12-03）

用户现在明确要求上传并整理合并旧PR，覆盖前述仅本地的阶段安排。PR138已获Windows review6156788729（最终86bf6cb3273211e997ef06e9d55b5dbaf30e15bb，COMMENTED正文ACCEPTED），已按授权合入main，merge `dbf86f20db335179050eff5ef8fecb7f37069ca1`；合并树与已验证head树完全相同。本批在新PR指向main，集中一次双端CI，不借PR138结果。

本批还包含联系人整行contentShape点击区域。上传前补了异步offer返回与早到终态的竞态防护：offer返回前暂停/清空不会使同一附件再发；每次offer使用新token，重复旧completion不能修改下一项；断开使旧token失效。AttachmentDraftTests新增以上异步负例，最终window检查通过。production build/PackageTests通过；完整原核集成最终日志 `/tmp/attachment-upload-integration.log`，结果以本轮实际退出码为准。原三项用户tests/files修改不纳入提交。

交接标识 `Tinkerzyx/Lan_Trans::13E2B9::WINDOWS-REVIEW`。交Windows审阅端：核最终完整SHA相对main的附件队列/选择预览/目录能力/异步context、暂停和失败恢复、整行点击，以及同SHA集中CI。在本任务Issue和PR双处给完整SHA、ACCEPTED或具体修改项、CI和证据边界，并汇总Issue116。接收且精确CI通过后下一owner Mac合入main。当前无Windows客户端换包或用户文件发送要求；后续同批实体验文件+多目录顺序/移除/暂停/失败，再发布版本。

旧PR清理只关闭完整head已为main祖先的项目并保留提交历史；仍有独立提交的Windows PR125/111/93/58和它们的base分支保留。删除远端已整合分支使用完整旧SHA的force-with-lease防止并发新提交误删，不删除本地分支或用户文件。具体清单和实际执行结果在本任务/Issue116回执。


## Windows复审修正（2026-12-03）

Windows review6163821991对旧最终f3423eb8414bbdc7e45fe6df09e1984fe86aec88给CHANGES_REQUIRED：CI47018083463 Windows成功/Mac附件测试失败；另有已接受offer仍active时断开/撤销丢失in-flight项，及原生产符号检查缺rg静默放行。原失败与skipped历史保留，不重跑旧代码冒称修复。

1. 原失败条件含URL对象数组相等。本地演示同目录`file:///.../目录`和`file:///.../目录/`URL不等但path相同；原CI未打印两侧，不能证明唯一根因。改按附件id（标准化文件路径）比较，仍检查offer数、暂停状态和列表精确内容，并在失败时打印实际offers/pending URLs/paths/expected URL。新增带/不带目录斜杠去重及目录类型回归；新云端结果仍须核验。
2. 模型统一interruptAttachmentBatch，在主动disconnect、kind10、withdraw清旧context/cards前恢复未完成的in-flight项，停止自动推进并作废旧token；保留旧source绑定，不跨重连自动发。已完成state4/5不重新排队。真实非零source context的测试覆盖主动断开/远端停止/withdraw×未完成/已完成，重连换context后旧callback/旧event无效。用HEAD旧模型编译这些新负例在断开保留断言退出-5，修复模型通过，确认这是生产缺口而非删断言。
3. 生产符号gate改Python检查两份nm输出，拒绝test API和原窗口/updater依赖，缺失/空/非法编码输出失败关闭；无rg运行依赖。新增正例/全部禁用符号/缺失/空/坏输出回归，加入原核检查入口。用PATH=/usr/bin:/bin:/usr/sbin:/sbin实际构建生产包，两个gate正常执行且通过。

实际本地检查：check-original-core-window.sh、SymbolGateTests.py、不含rg的build-macos-original-core-app.sh default、PackageTests.py、diff --check均通过；完整check-original-core-integration.sh结果见本轮handoff/回执，日志/tmp/pr140-fix-{final-window,no-rg-build,integration}.log。继续更新同PR140/Issue139，最终修复SHA集中双端CI一次，再交Windows复核；本轮不换用户实例/发文件，不合并失败版本。
