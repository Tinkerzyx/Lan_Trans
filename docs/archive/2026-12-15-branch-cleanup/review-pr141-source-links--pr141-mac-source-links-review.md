# Historical archive — not current instructions

Archived 2026-12-15. This is a historical receipt/task snapshot, not a current work order or current device/package state. Follow the live development and handoff documents for current work.

Source branch: `codex/review-pr141-source-links`  
Source commit: `5c03116a2df7fc2f9810e36803a6012fae6a99bc`  
Original path: `docs/reviews/pr141-mac-source-links-review.md`  
Archival form: complete historical document absent from main

---

# 回执查询与Windows源联接审阅（2026-12-03）

PR140修复最终 `d00ef173662efc9f0f19b7b3557bd5ddb8cebbb6` 云端CI47038387843已完成，Windows21步/Mac20步全部success，原附件失败及生产符号gate修复均核原始日志。当前读取PR140正式reviews、inline、Issue139/116评论，尚无对该修复SHA的新ACCEPTED；旧review6163821991对应f3423eb，仍为CHANGES_REQUIRED历史，不能算新接收。main保持PR138 merge `dbf86f20db335179050eff5ef8fecb7f37069ca1`，本轮未合并或替换用户包。

新任务Windows PR141，完整 `5e2591525db471cb415f99d812d4453bbdbdaeac`，同main base；源目录联接按实际内容物化，仅当前祖先身份重复判循环，兄弟重复目标完整保留。只读fetch后审14文件和既有调用路径；新增Python测试AST通过，未在Mac执行Windows DLL/WPF/NTFS junction，Windows本地测试证据来自对端回执。`git diff --check base head`仅share.cpp第1行因移除BOM露出原尾空白，不作为功能阻塞。没有网络格式、Mac接收路径或认证变化，仍产生普通文件/目录header并复用原连续CTR，Mac无需新增链接解码。

审阅发现P2：mainwinfile.cpp:175-179 顶层元数据失败或 Resolve 异常后直接 EndSendFile，未赋sourceError；目录子文件OpenSendFile失败路径429-431也只返回FALSE。offer成功后使源联接断开时，这些错误不会携所选源位置进入snapshot.transferError，不符合本任务承诺的精确位置错误。现有broken用例只在INSPECT，late用例只测循环；交Windows在这些退出路径保留路径/异常/及时GetLastError，并补offer后断链/无法打开子文件失败及恢复测试，保持默认数字日志不带路径。这是静态可见路径，未冒称Mac实际运行了Windows复现。

正式审阅：[回执](https://github.com/Tinkerzyx/Lan_Trans/pull/141#pullrequestreview-6164152929)，review 6164152929，COMMENTED正文CHANGES_REQUIRED（非GitHub REQUEST_CHANGES事件）。下一owner Windows修同PR141，给完整新SHA/本地结果/最终集中CI，Mac复审。PR140仍独立等Windows复审接收，不能混成同一个任务。

实际命令：`gh api pulls/140/reviews`、分页Issue139/116及最新任务；`git -c http.proxy=http://127.0.0.1:7890 -c http.lowSpeedLimit=1 -c http.lowSpeedTime=20 -c fetch.unpackLimit=1 fetch --no-tags origin refs/pull/141/head:refs/remotes/origin/pr141-review`成功；`git show`和`git diff`核定向源码。PR141集中CI47040809778在本次读取为 in_progress/None，Windows job144028389448已success，Mac job144028389155在打包阶段；未沿skipped PR运行47040697990称通过。新CI即使成功也不覆盖上述代码审阅缺口。

本资料独立分支，不移动PR140/141 head，不触发新的全量CI；三项用户tests/files修改保留未stage。当前无用户现场操作、发送或换包要求。


## 最终复审与融合（2026-12-03）

Windows补丁最终a789a4050c4cac8745ea7bf1aa9d2c81cd9f422b已补齐顶层元数据/Resolve/OpenSendFile/GetFileSize错误位置和即时系统码，新增offer后顶层目标丢失/入口删除/子文件锁定以及修复后新offer恢复字节和清错误回归。Mac复审review6164329434接收；精确CI47043358832 attempt1同SHA，Windows144036978639全部21步/Mac144036979016全部20步成功，已下载核source_links真实PASS，未沿初版CI或skipped事件接收新代码。所有增量diff --check和Python AST通过，Mac未在本机执行Windows夹具。

PR140修复版d00ef173...也已获Windows review6164186865正式接收，已merge f4c4a0e37e8735fb193c92af229bdac5ff2f2614；PR141随后merge 0ffb8d9c128f8ab45ee063e96e2814c4f704ea2e。最终main树389a156f82cd6f464c8379972604e04b13de7659等于预先git merge-tree计算，两已审head均为main祖先。合并时API base.sha仍显示PR创建旧base，因此实际读取main ref核对当前base，最终sha守卫API执行成功。main整合自动CI47045326380结果及同批包见Issue142回执；不因各分支CI已过而跳过真实组合验证。

下一任务13F2-R3/Issue142，操作卡docs/tasks/task-013f2-r3-integrated-device.md，先固定最终main同批包/hash并交Windows READY，再进行新附件列表/顺序发送和源联接内容及在线隐身实机。没有自动向用户发文件/关闭用户应用或发行。候选0.3.4，Mac源symlink策略仍独立待安排，Windows跟随源链接的实现不能冒称双端源策略一致。
