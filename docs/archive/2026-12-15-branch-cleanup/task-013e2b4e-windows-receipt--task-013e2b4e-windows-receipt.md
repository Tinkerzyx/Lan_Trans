# Historical archive — not current instructions

Archived 2026-12-15. This is a historical receipt/task snapshot, not a current work order or current device/package state. Follow the live development and handoff documents for current work.

Source branch: `codex/task-013e2b4e-windows-receipt`  
Source commit: `bc588ac9527c73879069b0d8b005c0139b141983`  
Original path: `docs/reviews/task-013e2b4e-windows-receipt.md`  
Archival form: complete historical document absent from main

---

# B4E Windows 静态审阅与 CI 核验回执

- 交接标识：`Tinkerzyx/Lan_Trans::13E2B4E::WINDOWS-ACCEPTED`
- 回执日期：2026-12-01（Asia/Shanghai）
- 审阅对象：[PR #55](https://github.com/Tinkerzyx/Lan_Trans/pull/55) / [Issue #54](https://github.com/Tinkerzyx/Lan_Trans/issues/54)
- 完整审阅 SHA：`4cd1ac4480da3808a0e26a7877b0f46b37335dd0`
- 增量基线：`211d93b24ecd9ba0099683e095cc84a5a3527f00`
- 结论：接收 B4E 阻塞修复子范围；P1、P2 在上述新 SHA 收口，无新增阻塞修改项。旧提交的拒收记录保留。

## Windows 实际执行

读取 AGENTS.md、docs/development.md、docs/handoff.md 和 B4E 交接；通过以下入口拉取和静态核对：

```powershell
git -c safe.directory=C:/360Sync/hobbies/Vibe_coding/lan_trans fetch origin
git -c safe.directory=C:/360Sync/hobbies/Vibe_coding/lan_trans diff --stat 211d93b 4cd1ac4
git -c safe.directory=C:/360Sync/hobbies/Vibe_coding/lan_trans diff --check 211d93b 4cd1ac4
```

fetch 成功；12 文件增量；diff --check 退出 0。使用 git show/diff 读取精确对象，未 pull 覆盖或 checkout 替换原工作区。

## 修正与确定性回归核对

### P1：展示提议与确认动作绑定

TrustBinding 固定完整 peer/ticket/fingerprint/address/port，经事件、TrustOffer、ChatModel.confirm、SessionClient 传入 adapter。io 全量比较展示 binding 与当前提议，native Confirm 仅使用展示快照的身份、票据与指纹。候选的 generation-only trust 不授权；旧默认 transport/mock 保留协议适配。

新增真实 Swift adapter/model/native 回归在主线程仍展示 A 时，从 io 安装同 peer 新端点 B，以及另一 peer 同 IPv4 的 B；旧 A 接受后，串行核验 B 的 known/configured 均为 0。随后主线程处理 B，B 仍须独立确认。测试 hook 仅测试编译，未新增生产覆盖开关。

### P2：presence 与公钥缓存容量分离

32 条 key 缓存门槛移到 LT_DReceive、presence 通知及有界发现动作之后。缓存满仅拒绝新 key 交换缓存/请求；原帧校验、端点冲突、来源保护和预算保持。

新增目录回归送入 33 个不同 peer/端点，检查第 33 个 online、40 秒名称/away/last_seen 更新及45秒仍 online；该 peer GETPUBKEY 无答复、offer 或自动确认，未通过扩大 key 缓存绕过问题。

### 其他修正

独立 Python 对端按新包核完整中文、emoji、换行及超时正文；同包重试只回执，不重复推进入站轮次。准备卡改为先输入 IPv4 并 Connect 启动监听，只观察发现，之后才核整指纹；本回执不派发客户端执行。

## 精确 CI

[Platform baseline / run 46548445947](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46548445947)

- head_sha：`4cd1ac4480da3808a0e26a7877b0f46b37335dd0`
- status/conclusion：`completed/success`
- Windows build and core regression：`completed/success`
- macOS arm64 toolchain and Swift C++ bridge：`completed/success`
- 两 job 全部步骤均 success；包含 core、Swift 集成、候选应用/离屏窗口及既有应用回归。

Windows 通过 GitHub API 独立读取 run/jobs 元数据，未使用旧 head 或后继 CI 替代。Mac 本机各检查通过依据 Mac 回执；本 Windows 未独立运行 Mac 检查或下载逐行日志。此次为静态审阅与 CI 核验，不能称作本机实测或实体双端验收。

## 云端反馈

- [PR #55 正式审阅](https://github.com/Tinkerzyx/Lan_Trans/pull/55#pullrequestreview-6123374702)
- [Issue #54 接收回执](https://github.com/Tinkerzyx/Lan_Trans/issues/54#issuecomment-7297133962)
- 总任务和旧发现入口已同步：问题在新 SHA 解决，旧 head 拒收历史不改写，PR 未合并、任务未关闭。

## 未测边界与下一步

本轮未构建、启停客户端、运行指纹诊断、回环或 LAN 广播、读取生产身份/Store、发送文字或文件。未改 Windows/版本/原 92 文件；现有本地未提交修改未纳入上传。

下一执行方 Mac B4F：固定本已审完整 SHA 和候选二进制 hash，结合 Windows 准确材料与端口回报，另派有界执行任务。当前接收不直接进入启动/发送。默认构建切换、文件 hex 缺口、附件/文件夹/图片、12E2 采用/替换回归和 13F 最终验收仍待。