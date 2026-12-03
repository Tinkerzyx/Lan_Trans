# 回执查询与Windows源联接审阅（2026-12-03）

PR140修复最终 `d00ef173662efc9f0f19b7b3557bd5ddb8cebbb6` 云端CI47038387843已完成，Windows21步/Mac20步全部success，原附件失败及生产符号gate修复均核原始日志。当前读取PR140正式reviews、inline、Issue139/116评论，尚无对该修复SHA的新ACCEPTED；旧review6163821991对应f3423eb，仍为CHANGES_REQUIRED历史，不能算新接收。main保持PR138 merge `dbf86f20db335179050eff5ef8fecb7f37069ca1`，本轮未合并或替换用户包。

新任务Windows PR141，完整 `5e2591525db471cb415f99d812d4453bbdbdaeac`，同main base；源目录联接按实际内容物化，仅当前祖先身份重复判循环，兄弟重复目标完整保留。只读fetch后审14文件和既有调用路径；新增Python测试AST通过，未在Mac执行Windows DLL/WPF/NTFS junction，Windows本地测试证据来自对端回执。`git diff --check base head`仅share.cpp第1行因移除BOM露出原尾空白，不作为功能阻塞。没有网络格式、Mac接收路径或认证变化，仍产生普通文件/目录header并复用原连续CTR，Mac无需新增链接解码。

审阅发现P2：mainwinfile.cpp:175-179 顶层元数据失败或 Resolve 异常后直接 EndSendFile，未赋sourceError；目录子文件OpenSendFile失败路径429-431也只返回FALSE。offer成功后使源联接断开时，这些错误不会携所选源位置进入snapshot.transferError，不符合本任务承诺的精确位置错误。现有broken用例只在INSPECT，late用例只测循环；交Windows在这些退出路径保留路径/异常/及时GetLastError，并补offer后断链/无法打开子文件失败及恢复测试，保持默认数字日志不带路径。这是静态可见路径，未冒称Mac实际运行了Windows复现。

正式审阅：[回执](https://github.com/Tinkerzyx/Lan_Trans/pull/141#pullrequestreview-6164152929)，review 6164152929，COMMENTED正文CHANGES_REQUIRED（非GitHub REQUEST_CHANGES事件）。下一owner Windows修同PR141，给完整新SHA/本地结果/最终集中CI，Mac复审。PR140仍独立等Windows复审接收，不能混成同一个任务。

实际命令：`gh api pulls/140/reviews`、分页Issue139/116及最新任务；`git -c http.proxy=http://127.0.0.1:7890 -c http.lowSpeedLimit=1 -c http.lowSpeedTime=20 -c fetch.unpackLimit=1 fetch --no-tags origin refs/pull/141/head:refs/remotes/origin/pr141-review`成功；`git show`和`git diff`核定向源码。PR141集中CI47040809778在本次读取为 in_progress/None，Windows job144028389448已success，Mac job144028389155在打包阶段；未沿skipped PR运行47040697990称通过。新CI即使成功也不覆盖上述代码审阅缺口。

本资料独立分支，不移动PR140/141 head，不触发新的全量CI；三项用户tests/files修改保留未stage。当前无用户现场操作、发送或换包要求。
