# B5C2B2B3AR2 窗口检查诊断

## B5C2B2B3AR2 离线窗口检查有界诊断（2026-12-01）

Windows已核R1完整c47bc4183ac7cfa3ce5060434decf55f4840c5de自然离线P2源码修复，但CI46640335351最终cancelled：Windows全steps成功，macOS在离线window步骤耗尽20分钟。直接读取check-run142617504008 annotations确认20m0s执行超时；job时间显示该步骤11:52:56开始后未完成，旧脚本同时包含swiftc与渲染binary、无阶段输出，不能据此断言卡在编译还是AppKit/布局/绘图，也不能说后续集成/综合检查成功。

本增量不再提高总job预算（仍20分钟）。新增POSIX run-check-stage.py：命令argv直接执行、独立session/process group，日志立即输出stage/deadline/elapsed；compile180秒、render60秒，超时124，原非零退出码保留。失败、超时及TERM/INT取消清理本次自建进程组，先TERM等最多3秒再KILL并回收直接子进程；清理期间屏蔽二次TERM/INT，不扫描/终止其他应用或runner。普通失败也清残留子进程。window步骤另有6分钟CI上限，保留完整编译和真实NSHostingView/位图/PNG验证。

WindowRender加标准错误即时阶段日志：app-init/app-ready、icon-load、activation-policy、fixture-model、hosting-view、window-create、layout、bitmap-allocation、cache-display、png-encode/write、cleanup/complete。输出仍为真实窗口PNG，运行前只移除build/ipmsg-core/window.png旧生成物，避免失败时复用旧图；不生成替代图片或跳过布局。fixture明确设置window不自动release、清contentView/close及model.shutdown，仍不实例化网络transport或生产Store。

新增CheckStageTests合成子进程：成功输出/退出0、退出7保持、失败父进程遗留子进程的清理、忽略TERM的父子进程超时124及取消143，验证无仍运行fixture进程（僵尸视为已终止）；每例有外层时间界限。测试只在检查自身临时目录/自有process group，不用pkill/宽泛PID扫描。window脚本每次执行这些检查后再编译/渲染，未删旧模型断言/图像输出。

本地 `python3 tests/session/CheckStageTests.py` 初版退出0；完善普通失败子进程清理后，最终 `bash tools/check-original-core-window.sh` 退出0（/tmp/b3ar2-window-final.log），完整新fixtures均通过，compile1.6秒/render0.7秒。`bash -n tools/check-original-core-window.sh`、`git diff --check`通过；检查新PNG签名/IHDR为2080x1440、196115字节。旧版记录 /tmp/b3ar2-window.log 亦退出0，不将旧版结果冒充最终版。本轮没有本地复现云端卡住，根因仍待新云端日志确认；本增量保证卡住及时失败/定位，不把本地成功当新head云端收口。

只改检查工具、fixture、workflow与文档，产品/原核P2源码/Windows/原92源/版本0.3.4不变；本地未重跑未变产品全套，新完整SHA云端须跑全部。用户三项tests/files不纳入，legacy hex/准备态last-card/early EOF和B4F补证保持。无用户客户端/生产Store/LAN/用户文件操作；正式附件仍关闭。

下一Windows审有界runner/自有进程清理、阶段日志、实际渲染覆盖及新精确SHA完整CI，在本Issue与对应PR双处回执；失败按新stage反馈，不能仅将总预算再次增加。W1仍STATIC_ONLY/实际Windows合成向量待独立提交，EF/EC字段分层不改。CI及R1范围接收且字段证据明确后Mac再B3B实际就绪/Enable/旧动作撤销/图片隔离，再hex/目录图片/12E2/13F。无需启动客户端或用户配合，不合并关闭发行。

最终复核：补充NaN/Infinity/0/负deadline在启动前拒绝的用例后，`bash tools/check-original-core-window.sh` 再次退出0（/tmp/b3ar2-window-verified.log，含最终runner fixtures、compile1.6秒/render0.7秒及真实PNG），`git diff --check`通过。此为有界检查/诊断收口的本地证据；新head完整云端结果仍须另核，不标CI成功或R1正式接收。
