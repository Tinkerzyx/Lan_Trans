# B4G 默认开发构建切换

## B4G 标准Mac开发包切换原内核（2026-11-30）

用户说明Windows已汇报并要求下一阶段。独立读取Issue56/PR57及总任务近期评论，尚未见新增Windows独立现场回执，保留B4F补证项；不否定用户现场双向文字通过，也不伪写已收齐Windows路径/hash/EXIT/指纹对比。下一阶段可独立推进构建路由，不重启实机。

标准`bash tools/build-macos-app.sh`或`production`现在委托已有原内核builder的default模式，产物仍build/macos-app/LanTrans.app及LanTrans-macOS.zip、bundle ID com.tinkerzyx.lantrans.dev、VERSION.txt和官方图标不变。复用同一原内核UI适配，未另造传输；不链接旧MacSession。显式candidate模式仍输出build/macos-original-core-app并保留独立bundle ID。

旧生产实现保留显式`bash tools/build-macos-app.sh legacy-production`，独立build/macos-legacy-app输出与com.tinkerzyx.lantrans.legacy.dev，防覆盖默认包；`test`入口和旧C ABI/附件回归库不变。PackageTests增加默认包原核Start/Tracked/Confirm符号、禁止LT_MS/测试API/竞态hook、正式bundleID与原mac源码材料断言。原图标/七帧来源/系统依赖/签名/ZIP可执行权限与中文空格路径验证保持。CI旧test模型验证仍用legacy测试库，最终production打包检查现在明确验证新原核包，不能把旧测试库误称新核附件已测。

已知功能边界：新默认开发包仅发现/明确指纹/文字，附件按钮继续禁用并显示正在接入；旧实现文件功能可用性仅由显式legacy构建保留，不声称新默认支持文件/目录/图片或hex。此为开发构建路由切换，不安装/覆盖用户应用、不发行、不合并，VERSION保持0.3.4。原已固定B4F实机材料不变。

实际`bash tools/build-macos-app.sh production`退出0（/tmp/b4g-default.log）；`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b4g-package.log）。`bash tools/build-macos-app.sh legacy-production`退出0（/tmp/b4g-legacy.log），额外nm核旧_MSCreate存在/无_ICStart/测试API，legacy bundle ID正确；两种包隔离。只构建未启动生产应用/身份Store/局域网。本轮不重跑未改网络/Swift全回归；用户三个tests/files修改保留未纳入，工作区额外hex仍是已知缺口，完整文件检查不能报通过。git diff --check通过。

下一Mac B5A复用已有MacFiles/FileGrant/FileWire与原监听/worker的适配，先梳理所有权、授权、取消和单端口规则并实现最小连接桥，再接普通文件/目录/图片；同时定位Windows B4F回执实际链接。Windows本轮只审构建入口/产物隔离及同SHA CI，不运行或发送。默认包切换不等于12E2替换全回归或13F验收完成。
