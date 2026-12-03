# 13E2B8 Mac 交互收口与双端代码融合

交接标识：`Tinkerzyx/Lan_Trans::13E2B8::WINDOWS-REVIEW-AND-INTEGRATION`。

用户已确认当前本地界面并要求上传、双端构建和代码融合；此前仅本地／不上 GitHub 的限制由本次明确请求更新。本次为开发代码融合，不是正式发行，不升开发候选版本 0.3.4；后续编号功能发行统一按 VERSION 规则增量一次。

## 本批增量

基于已审 Windows PR136 完整 `7a727034510a17a96d191617d87a757ad87f5a1d`，加上 Mac 审阅资料 `211641bdbc9d8bc438c46f57e19e712f9b69e6b6`，本批不修改 Windows 生产协议或原核。

- 联系人栏移除解释文字／第二条分割线／附近设备小标题，选中只保留背景。
- 状态改为单击在线／隐身按钮，使用用户上传的原始透明 PNG，资源随包拷贝；不替换官方应用图标。
- 启动只清初始焦点，之后点击编辑正常。聊天、文件、目录、图片卡片按收发方向左右排列。
- 气泡背景为完全不透明 `#183E76`，白字；文件气泡按内容收缩，长内容限宽，缩略图保持比例，进度条不撑满整行。
- 原生输入框 Enter／小键盘 Enter 发送，Ctrl+Enter 换行；marked text 交给输入法，避免候选词确认触发发送。send 沿既有 model.canSend。
- 文件和文件夹支持拖入右聊天区或输入框，松开沿原 offerSelectedFile 发送，每次一份。异步 provider 绑定拖入时 generation/peer/native context，完成后重核当前 binding；未连接／忙／多项／非本机 URL／缺失路径／不支持目录有明确提示。没有自建网络或文件读取内核，图片拖入按普通文件处理，原图片专用按钮保持。

## 本地核验与边界

`bash tools/build-macos-original-core-app.sh default`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"`、`git diff --check` 均通过。实际查看离线渲染的双向文字和同截图 text.txt 49字节等待卡，卡片已收紧。真实输入组件测试 Enter/小键盘发送、Ctrl换行、marked text不发送均通过，现加入 WindowRender 随最终 CI 执行。测试初次将 NSImage.name 误作属性导致编译失败，已改 setName，最终结果以修复后的执行为准。

用户预览期间正常打开了本地包，截图可见 text.txt offer 卡；不能据此宣称拖放所有系统来源／目录接收／新版本双机在线隐身矩阵均通过。此次不主动重传用户文件，不清密钥或缓存。三项用户 tests/files 修改不纳入提交，CI 使用已跟踪的原版本。

## 集中融合安排

使用一个汇总 PR 指向 main，保留前序 13 系列提交及审阅历史，不逐个小步再次跑双端 CI。精确最终 head 集中 workflow_dispatch 一次（若 PR 未带 ci:full，轻量 skipped 不算通过），核真实两端 job/step 和产物。不借 PR136 旧 SHA 的绿色状态替代本批。

Windows 审阅端：审本批 Mac 交互／资源打包／输入法／拖放异步绑定与既有 Windows 行为兼容，并核汇总 PR 的精确最终双端 CI。参考 PR135 review6152753583、PR136 review6155474978，前序代码已分别由另一端接收。反馈需标明最终完整 SHA、ACCEPTED 或具体修改项、CI run/job、审阅与执行边界；放本任务 Issue 和汇总 PR，并汇总 Issue116。

接收后 owner=Mac：核远端 head 和 main 未移动，完成汇总代码合并；保留历史旁支 PR，合并不等同发行或新实体全矩阵通过。若需要修复，更新同一汇总 PR，以修复后最终 head 复验。后续双方同批包验在线隐身、自动密钥与拖放操作，等待明确执行卡后再换包，不沿旧 READY。
