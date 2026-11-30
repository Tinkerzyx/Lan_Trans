# LanTrans 13B 独立构建回执

状态：Windows已静态接收c98e78b，未合并PR；构建与窗口依据Mac回执和用户反馈。2026-11-30；分支codex/task-013b-build，包含13A修正8cf4bbc；父任务#1、本项#4。产物为上游IPMessenger0.14.3实验版，不是LanTrans发布版。

## 构建与产物

工具链：完整Xcode27.2 / Build27B52、SDK27.2、arm64；首次初始化检查退出0。脚本bash tools/build-ipmessenger-baseline.sh复制上游至build/task13b/source并使用Debug/arm64，CODE_SIGNING_ALLOWED=NO。原工程最低版本11.5被当前SDK拒绝，首轮失败；仅以命令参数MACOSX_DEPLOYMENT_TARGET=12.0重试成功，未修改原始工程，也未决定LanTrans产品最低系统。

Sparkle锁定2.10.1，revision ab7d71291238df6e0492143b120c9b696a35f603。原生解析先完成Git检出，二进制下载长期无进展；从Package.swift列出的官方URL正常下载zip，SHA256=4c2e48a3e50ebcc2c88a58a4c7264a1a99c3c31857ce754357afb9cdb323022a，与manifest一致。查阅SwiftPM缓存实现后将原始zip置入正常缓存，未修改依赖manifest/URL。SwiftPM读取缓存、校验、解包后构建成功。脚本支持可选LANTRANS_SPARKLE_ARCHIVE路径并先严格校验哈希。

首次成功构建和加入可选缓存参数后的再次运行均退出0、BUILD SUCCEEDED。file确认Mach-O arm64；Info.plist=0.14.3 / 267C0 / 最低12.0；otool确认Sparkle2.10.1及系统框架。有NSDrawer、SecAsn1等上游旧API弃用警告，未掩盖或改写。

本地产物：build/task13b/DerivedData/Build/Products/Debug/IPMessenger.app；压缩包build/task13b/IPMessenger-0.14.3-arm64.zip，SHA256=6bc77babefe5ed02a63a5655e705571079ca7ca7fc52d2329e6e43a950476c24。日志为build/task13b/resolve.log、build.log、rebuild.log和framework-download.log；均为本地忽略产物，不放源码历史。

## 启动观察

检查现有LanTrans占用2425且34259空闲后，执行open -n应用路径 --args -PortNo 34259 -StandardLogEnabled NO -AlternateLogEnabled NO -SUEnableAutomaticChecks NO。进程存在，UDP/TCP34259监听；原LanTrans保持2425，无强退或修改生产身份。原版会执行自身启动和上线广播，使用独立端口，不算与其他设备的互通测试。原版使用自身IPMessenger配置与密钥标签，未读取/迁移LanTrans身份或信任存储；没有宣称原版运行完全不产生配置/密钥。

CUA窗口绑定两次超时，未直接观察窗口。用户先报告Dock图标/运行指示但无界面；源码MainMenu.xib确认Message→New Message对应⌘N，用户按提示操作后明确反馈“已出现新消息窗口”。此为用户辅助窗口观察，不冒称Agent截图核验。未发送消息/文件或开展13C；应用未被擅自关闭。

## 许可与源码保全

锁文件、Sparkle2.10.1完整LICENSE及原Acknowledgement.pdf的提取文本保存在docs/references。致谢列明Sparkle、bsdiff/bspatch、sais-lite、Ed25519、SUSignatureVerifier版权和条款，许可说明见构建文档；正式分发还须随最终采用模块保留通知，不将本实验包当作已签名公证发布。

13A原始92文件逐一哈希一致，文件集合也无新增；初次原工程解析产生的Package.resolved已移至文档并清理生成目录。源码产品版本仍0.3.4；Windows、正式Mac代码和原三个测试文件未纳入本项改动。文档/脚本diff检查及bash -n通过；全PR范围保留13A原快照四处既有空白诊断。

## 交接

Windows只需静态审阅锁版本/许可、构建入口、命令与上述证据边界，不要求运行Mac应用或开展现场传输。接收后进入13C：先做现有合同与上游差异的离线对照，再发具体两端实机任务。13A PR#3尚未合并，本项PR以该分支为base，避免重复审阅原始快照。构建与启动通过不代表IPDict、目录、图片或加密附件已兼容。
