# 13F3-D6 能力协商修复单次实机复测

标识 Tinkerzyx/Lan_Trans::13F3-D6::CAPABILITY-RETEST；关联Issue116/PR122。运行完整9586294337f388ff364e530832c9032ce4bb6f72已被Windows ACCEPTED，成功CI46778440025。CI checkout dfc06298b3af8ebb77c54cdc37d30db2c7a2ad1e同tree3a12815125869e9036d5a1e5aaeca0056e5eb2f4。清单见../references/task-013f3-d5-retest.json，不沿用D4实例/READY。

Windows已核新EXE hash fed24fc74d60d1ce35c7adf3bc5829df63ec886a3e26c88518d6e2d9bf585637，PID50144，WLAN192.168.1.3，TCP/UDP2425唯一owner，新receive-once空。对方agent负责只保存本轮一次gui900并核目标bytes/hash。
Mac已取artifact15556258469解包并核codesign、实际EXE2991392/hash eb850b200af067f7e1eee7e575bc51e5f2fcd115b5e2bcd7cb6c49d9dc874848。新app build/task13f3-d5-ci/mac-extracted/LanTrans.app；样本build/task13f3-d5-ci/single-test/send/gui-900.json，900/hash c031d3cbdc37699d7c6765bd4bba658b3b41611b5681243b9e742a67123a2508。

用户本轮已授权新包测试，无需重复问许可。当前Mac桌面控制工具不可用：由用户正常退出旧程序（CmdQ），从固定新app启动，再连接192.168.1.3，沿正常身份确认流程核对指纹；先不发送。Mac agent用进程实际路径/hash/端口只读核新实例，用户打开诊断详情提供B分类数字。就绪后只选择上述样本发一次，Windows agent保存一次到新receive-once/gui-900.json核精确bytes/hash；成功或报错均停止。用户提供Mac诊断A/卡片终态，Mac汇总A-B和Windows结果。不换其他文件重试，不把单例PASS扩大到目录/图片矩阵，ZIP另列。桌面工具不可用不冒称已切包、读取UI或发送。

反馈Issue116及本卡PR，含标识、runtime/资料完整SHA、实际实例路径/hash/PID/端口、B/A、样本及目标hash、PASS/FAIL/NOT_RUN、下一owner。下一当前用户正常切Mac新包→Mac核实例→单次发送/Windows保存→Mac汇总。历史FAIL保留，不合并关闭发行。
