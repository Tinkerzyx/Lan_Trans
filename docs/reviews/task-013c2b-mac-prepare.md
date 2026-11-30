# LanTrans 13C2B Mac准备回执

状态：固定材料已构建核验、已正常启动且唯一2425监听；等待Windows准备回执，未派13C2C。交接标识Tinkerzyx/Lan_Trans::13C2B::MAC-PREPARE，接收方Mac协调端；受测源851d8d98e5d4c2649497800d0f515796bd27570b，当前准备文档head以Issue/PR为准。

## 固定来源与构建

通过git archive从固定commit只导出原版92文件、基线构建脚本、Sparkle锁、原文件清单及VERSION.txt，解到build/task13c2/baseline；不使用带有三个未归属测试修改的工作树内容。执行bash build/task13c2/baseline/tools/build-ipmessenger-baseline.sh，退出0，BUILD SUCCEEDED；Xcode27.2/SDK27.2，Debug arm64，实验最低12.0，Sparkle2.10.1，原版0.14.3 / 267C0。原92文件逐项SHA256与固定基线清单相同，未变动上游源码。

app位置build/task13c2/baseline/build/task13b/DerivedData/Build/Products/Debug/IPMessenger.app；主程序大小866776字节，SHA256=d993b4fd0f577d20206f0759aaf1bbb66322f9e0782fbec3f4b1a1c378e2e40e。原版app含系统和Sparkle依赖，不是LanTrans正式发布产物。构建日志build/task13c2/mac-build.log，来源记录source-sha.txt、mac-material.json，均留本地忽略目录。

## 启动及参与条件

用户明确确认旧LanTrans和先前IPMessenger已退出、两端同网可配合。Agent随后pgrep确认两应用无进程、lsof检查2425/34259无监听；这些检查非零退出的含义为未找到匹配，而非伪称检查程序运行成功。

仅正常启动上述固定app，参数-PortNo 2425 -StandardLogEnabled NO -AlternateLogEnabled NO -SUEnableAutomaticChecks NO。启动命令退出0；后续pgrep仅一个IPMessenger，lsof确认该进程UDP2425及TCP2425监听，无LanTrans进程。原版自身可以执行上线广播和使用其IPMessenger配置/密钥；没有声称完全无网络/存储动作。未改身份/信任、防火墙或系统策略，未强退用户应用。

本轮未重新用CUA直接观察窗口；13B已由用户确认⌘N可打开原版窗口。本轮窗口显示/权限提示在现场前按实际核对，不把13B旧窗口观察当新窗口证明。已启动正确实例需继续复用，不重复打开。未收集地址/指纹/历史或发送测试文字/文件/图片。

## 下一步

Windows执行端完成同固定源码材料/正常启动/唯一2425准备，并在本Issue及对应PR回传。Mac协调端接收两端准备后才派13C2C。双向发现、两条固定文字、加密状态、持续运行等现场结果全部未执行；用户同网确认不替代互通验证。
