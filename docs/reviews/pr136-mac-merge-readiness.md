# PR136 Mac 审阅与合并条件（2026-12-03）

交接标识：`Tinkerzyx/Lan_Trans::13E2B7-WINDOWS-UI::MAC-ACCEPTED-MERGE-ASSESSMENT`。

Mac 已发布[正式审阅回执](https://github.com/Tinkerzyx/Lan_Trans/pull/136#pullrequestreview-6155474978)，事件类型 COMMENTED、正文结论 ACCEPTED。

审阅对象为 [PR136](https://github.com/Tinkerzyx/Lan_Trans/pull/136) 完整提交 `7a727034510a17a96d191617d87a757ad87f5a1d`，base 为已获 Windows 接收的 [PR135](https://github.com/Tinkerzyx/Lan_Trans/pull/135) 完整提交 `5c3bf35536ba04825c3cbee334f9f1173dbe48cd`。PR135 接收记录为 review `6152753583`，事件类型 COMMENTED、正文结论 ACCEPTED；不能称为 GitHub APPROVED 事件。

## 代码审阅

结论：**ACCEPTED，无已发现的阻塞修改项**，范围为 PR136 的 16 文件增量。

- `LT_SetVisible(uint32_t)` 拒绝非 0/1，保留现有 Windows ABI；调用经既有 API 锁和原生消息循环串行执行。XML snapshot/result 增加 visible，网络包格式不变。
- 隐身清空延迟回答队列并撤销 presence 定时器，广播 EXIT 并向已知有效端点补发。legacy / IPDict 两类发送入口均抑制 ENTRY、ANSENTRY、ABSENCE；公钥、聊天、文件流不受此模式过滤。
- 恢复在线重新发现，停止引擎后重置为默认在线。现有 EXIT、priorityHosts 和 WPF 历史合并路径保留离线联系人与会话；公钥／聊天本身不使已 EXIT 联系人恢复在线。
- WPF 状态入口在原核确认后提交，切换期间禁用、错误回退，草稿不清空；设置动作移到侧栏底部。实际菜单 PNG 已查看，与自定义扁平模板一致。
- Windows 提交带有真实引擎 visibility 回归、文件请求／接收流中切隐身回归，以及独立 WPF 操作脚本。WPF 的本地执行来自 Windows 回执，本机未执行 Windows DLL / WPF。

## 实际核验

通过 GitHub API 拉取 PR136 元数据、16 文件补丁、最终 CI run/jobs/logs、PR135 reviews、main 与全部 open PR。起初直连 Git fetch 无响应，终止本次 fetch 后用仓库已有的本机代理按单条命令重试成功，没有修改全局代理。审阅中曾用隔离目录恢复补丁，随后逐文件计算 Git blob SHA，全部与 GitHub 返回的 16 个 SHA 相同；隔离检查产物在本机 `build/reviews/pr136/`。

实际执行：

```text
git -c http.proxy=http://127.0.0.1:7890 -c http.lowSpeedLimit=1 -c http.lowSpeedTime=20 fetch --no-tags origin refs/pull/136/head:refs/remotes/origin/pr136-review
git diff --check 5c3bf35536ba04825c3cbee334f9f1173dbe48cd 7a727034510a17a96d191617d87a757ad87f5a1d
git merge-base --is-ancestor 5c3bf35536ba04825c3cbee334f9f1173dbe48cd 7a727034510a17a96d191617d87a757ad87f5a1d
```

fetch、精确增量 whitespace 检查和 ancestor 检查均退出 0。补充以 Python AST 解析三个变更的 Python 文件，解析 MainWindow.xaml 并检查重复 Name，均通过。隔离目录 `git diff --no-index --check` 因目录存在差异返回 1，且无 whitespace 错误；最终以实际两个 Git 提交之间的退出 0 为准。未为此审阅触发新 CI。

[最终集中 CI 46924381847](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46924381847) 的 event 为 workflow_dispatch、attempt 1，head 精确为上述 `7a727034510a17a96d191617d87a757ad87f5a1d`，completed/success。Windows job `143614867173` 全部 21 步成功，Mac job `143614866249` 全部 20 步成功，无失败或跳过。下载并读取日志，实际出现 `Running tests/visibility.py`、隐身 EXIT／心跳抑制／被动发现／双向聊天、恢复在线／历史身份保持／EXIT 后公钥聊天不复活，以及文件分段请求和已协商接收流中切隐身仍字节一致的 PASS。

同批可用 artifact 为 Mac `15632700218`、Windows GUI kit `15631132524`、Windows build `15630129138`，API 显示均未过期。此次没有下载或启动这些新客户端，未核产物内部 EXE/app hash，不能把它们记录为实机 READY。

## 合并判断和下一交接

GitHub 当前 PR135、PR136 均为 mergeable=true / clean；PR136 base 是 PR135 功能分支，且 base 为其祖先，技术上可合入该开发分支。**本次代码审阅与精确 CI 已满足这一增量的代码接收条件。**

main 仍为 `d89c3a2824d8a9f00173cb8895675e103559862b`；PR136 相对 main 有 104 个提交。API 当前显示 76 个 open PR，其中沿 PR136 的 base 链到 main 有 69 个 PR，另有旁支。main 未设置分支保护、无强制 required status checks；GitHub 按钮可用不代表这些历史依赖、旁支和实机验收已全部收口。不要逐个小 PR 重新跑双端 CI，也不要将 PR136 合入 PR135 描述为整批已进入 main。

建议先完成本批新增状态的双机实测，再以包含最终已审 head 的一份汇总 PR 指向 main，核对整体差异和保留历史审阅／CI证据后合入；不必为 69 个历史小步逐个重测。此建议是验收安排；当前没有代码修改阻塞，也不需要重复已成功的用户目录／图片传输。本次用户要求审阅并判断能否合并，未执行任何 GitHub merge、关闭或发行。

下一 owner **Mac**：固定上述同一次成功 CI 的双方实际包、内部 hash 与测试卡；交 Windows 执行端正常换同批新实例并回 READY（实际 PID/path/hash/唯一端口/当前地址与日志），不能沿用旧 READY。随后双方验证在线→隐身→在线、另一端绿点与历史、隐身仍发现他人、公钥／已有消息不复活在线，以及 Mac 自动密钥连接／同 key 重连。等待现场确认前不先发新文件，不清用户缓存或身份。反馈在 Issue134、PR136，并汇总 Issue116；实体结果未完成前保持 NOT_RUN。

三项用户 `tests/files` 修改完整保留，未 stage。审阅记录使用独立资料分支，不改已审 PR135/136 的 head；不增加版本或运行实例。
