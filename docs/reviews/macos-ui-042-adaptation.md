# MAC-UI-042-M 回执

Windows来源8c1cbadb0d9d21a52678f7e770c44000cdcd4730（PR153/Issue154），复审ACCEPTED。Git网络超时，API逐blob导入并重建完全相同tree e4d2df00a741cd569a5140a5e4815e568eba2b21，Mac独立codex/macos-ui-042开发。VERSION沿0.4.2，不bump。

## 适配

tools/macos-vector-icons.py直接将九份批准SVG的原M/L/H/V/Q/C/Z几何编译为SwiftUI Path，保留evenodd及Folder圆头笔划。运行无PNG放大/Downloads/XAML依赖。生成段位于LanTransApp.swift。Composer只用FileAdd/FolderAdd/ImageAdd，内容只用File/Folder/Image；AddContact/Refresh等尺寸、Settings同素材。共享圆角半透明深色hover/pressed底、无描边阴影，disabled降低透明度，tooltip/AX名称保留。Settings打开既有诊断，不虚构其他设置。

新增本地LT_ICRefreshContacts借用原presence refresh，不切联系人、不停止传输；隐身不公告。此无字符串参数C入口不改wire。消息和附件底部真实状态·时间，保留日期/错误及进度；state4发送完成不称对方保存。FileCard首次date不随进度刷新。目录优先原offer FA2，folder.png仍目录；README普通文件；普通图片后缀只改变图标，不开启图片预览或改变传输模式/上限。状态更新保留原metadata。

联系人使用LazyVStack，内容trailing22pt而ScrollView延伸到侧栏内右缘，AppKit overlay窄滑块/透明轨道/无箭头，保留原生像素滚动；输入框显式overlay。未仿造逐条滚动。

## 实际检查

- `LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-original-core-integration.sh` exit0（/tmp/ui042-integration.log），核心/Swift/目录图片聊天/取消恢复/slow drain及停滞超时保持。ModelTests新增folder.png/README/大小写图片及普通图片传输模式不变断言。
- 最终hidden refresh断言按check-ipmsg-core.sh同参数单独编译执行PresenceTests.mm exit0（/tmp/ui042-refresh.log），刷新不泄露隐身。
- `bash tools/check-original-core-window.sh`最终exit0（/tmp/ui042-render-scales.log），输入法/Enter/CtrlEnter、附件草稿回归保持。WindowRender新增混合类型、终态及--1x位图，实际1040×720/2080×1440，浅1x/浅深2x图见ui042-mac-*.png，已实际查看。截图可视范围不含所有下方卡，不宣称全部同时可见。
- `bash tools/build-macos-original-core-app.sh candidate` exit0（/tmp/ui042-app.log），严格codesign通过，app0.4.2，hash0355bfa8f3f4f195063cba37b2a399a664fd1a0dab8e4b2ba0df1a2df669119a。最后fixture/文档更改不改生产源码。diff检查通过。Windows执行据其回执，不冒称Mac运行WPF。

## 未测边界

真实触控板、hover/键盘焦点及系统始终显示滚动条下的像素测量/物理混合DPI尚NOT_RUN；本次原生控件实现和离线渲染不等于这些现场检查。Mac仍仅会话内消息历史，无持久聊天历史重开功能，本任务不新增历史系统，不借Windows历史测试称Mac已通过。真实0.4.2混合类型收发及关闭复开NOT_RUN。

未替换/Applications的0.3.5，未发送用户文件/CI/main合并/CloudBase发布，根工作区3项用户tests/files不stage。下一Windows按最终SHA审Mac几何/类型/刷新接口/滚动实现，回ACCEPTED或修改意见；双方同源本地接受后安排必要的实机UI/混合类型验证，再整批融合及最终一次CI。
