# B4F 固定候选材料与执行卡

## 13E2B4F 固定材料与执行交接（2026-11-30）

Windows已在Issue54/PR55正式接收完整4cd1ac4480da3808a0e26a7877b0f46b37335dd0的P1/P2修复；独立读取精确CI46548445947双端success。未修改运行时代码，基于该完整SHA构建候选并固定到build/task13b4f/同SHA/，不会被普通候选重建覆盖。原版本0.3.4/标题LanTrans Ver. 0.3.4保持，无发行增版/默认替换。

实际`bash tools/build-macos-original-core-app.sh`退出0（/tmp/b4f-build.log），`codesign --verify --deep --strict`退出0；nm核_LT_ICStart/_LT_ICConfirmPeer存在，_LT_MS/LT_ICTest/testReplaceEndpoint不存在。实际exe SHA256=6ebaa802ce90839dfdd42e0bebd7588ebc174207939a1ea717619257d97cda29；zip SHA256=e2ef4e68edc647693b4d7228cd6a14be57bc1e8025e6829051fd4603011c7867。完整manifest见docs/references/task-013e2b4f-materials.json。此docs提交SHA与runtime SHA分开，不要求重建同一候选。

只读lsof核旧IPMessenger PID46819占UDP/TCP2425，其路径为早先原版baseline；未退出/强退或启动新应用。Windows此前Issue52固定材料版本0.3.4、source851d8d98e5d4c2649497800d0f515796bd27570b，task13c2b/windows-baseline/dist EXE SHA256=b4fa87031c75b4ac3ee98d02725f36c9aa568e55599f4372460197def3aff73d，不能与根dist同版本不同hash混用；当前PID/IPv4/材料需执行前重核。

用户当前WindowsIPv4与两端可配合时间已异步询问，尚未收到，不将过去同网确认当作当前地址。B4F执行卡docs/tasks/task-013e2b4f-device-execution.md已写具体双方职责/当前READY回报/后续正常退出旧实例→Connect启动监听且仅发现→全指纹确认→各一条UTF8文字→一次重连拒绝→正常退出释放端口。发现或其他步骤失败停在该步，不循环重启/发送，不派附件任务。

当前完成的是材料固定和交接，不是实机执行或双机验收。Windows接收后先回报精确材料/当前地址/占用READY或阻塞；收到用户可配合信息后Mac协调执行。未运行生产Prepare/读取生产Store或广播LAN。三个用户tests/files修改未纳入，hex缺口/附件文件目录图片、12E2替换回归/13F仍待。git diff --check通过，docs-only无新增代码回归；不能以新文档CI代替runtime已通过的CI或实机观察。
