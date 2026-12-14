# Historical archive — not current instructions

Archived 2026-12-15. This is a historical receipt/task snapshot, not a current work order or current device/package state. Follow the live development and handoff documents for current work.

Source branch: `codex/task-013f3-d8w-dispatch`  
Source commit: `92e01ead97f6e21edd1b55d93aba04cc7d5f332d`  
Original path: `docs/tasks/task-013f3-d8w.md`  
Archival form: complete historical document absent from main

---

# 13F3-D8W Windows执行任务

正式执行入口：https://github.com/Tinkerzyx/Lan_Trans/issues/127

交接标识：`Tinkerzyx/Lan_Trans::13F3-D8W::IMPLEMENT-NOW`
交接对象：**Windows 开发执行端**；状态：**待执行生产代码开发，不是再次审阅Mac材料**。

Mac日志PR126完整`b66b5be1c7440b8e1ee23a2655c99dae1cf8b71c`已经Windows正式ACCEPTED，精确CI46831637765 Windows21/Mac20全部步骤success。Mac侧本轮无剩余修改。当前不具备双端现场复测条件，缺本任务的Windows生产实现和Mac接收。

## 基线和一次集中CI

请从已审Mac日志完整SHA `b66b5be1c7440b8e1ee23a2655c99dae1cf8b71c` 新建Windows实现分支，以该branch为base交一个D8W汇总PR。这样最终一次CI直接产生同时含Mac日志和Windows修复的双端包，避免随后再拼包重跑。

Windows审计PR125完整`894c974b2550e7e2b57cf0328c473a8d63375766`已被Mac接收，CI46825203972双端success。需要其真实接收/cache测试时，挑选已审的测试/脚本/审计文件纳入实现分支，勿覆盖双方handoff或替换patched upstream。Mac已纳入同blob公开fixture及真实parser/grant测试。

先连续完成本地实现/定向测试，开发中可备份，不逐小项ci:full；整个D8W完成后一个最终完整SHA集中双端CI+Mac审阅。不合并、关闭Issue或发行。

## W1 配套日志（必须本版完成）

默认启用有界本地日志和无需开发工具的导出入口，side=windows、运行EXE SHA256、本地session/sequence/time_ms、方向、offer/requestpacket关联整数、阶段、原停止原因/result、bytes。记录真实cached/advertised/selected hostStatus、keyCapa、authenticated EC、构造请求command/CBC suite、查询/回复及cache更新前后值，能够直接区分准备/协商、请求生成、TCP、正文首字节、保存、取消/拒收/超时。

参考Mac合同docs/reviews/task-013f3-transfer-journal.md：内存128、磁盘两份约256KiB、溢出/写盘失败计数而不阻断业务、跨启动保留并可导出。数值可用十进制但须明确schema/字段；以offer/requestpacket跨端关联，双方本地transfer/context并不相等。日志里不带identity/IP/文件名/路径/正文/key/原帧，不能把观察阶段直接当成唯一责任方。

## W2 安全刷新和失败路径

已证缺陷：持久化旧keyCapa40500004可加载；同key签名新EC并未刷新legacy缓存；原编码器随后生成00c00062/40100004，Macouter拒绝。Mac当前新ANS公钥能力41d00004。生产文件接收路径必须避免继续用旧缓存生成这种无ENCFILEOPT请求：明确协商权威来源、同已确认key与源绑定、有界查询/重试和等待状态/取消/offer过期；协商失败明确终止，不在UI继续只报笼统发送方拒绝。

不得每条已认证消息EC直接覆盖legacy缓存：Mac聊天LT_CSign/Seal EC40500004、文件LT_CSealFile EC41d00004；也不得简单OR永不撤销。检查MsgAnsPubKey的pubKey.Set路径是否保持既有key/pin约束，不能靠未认证异key或端点变化扩大信任。不能清pin/cache/注册表或接受明文/无正文加密绕过。

## W3 必要回归

复用PR125真实ResolveMsg→ResolveDictMsg→CheckVerify及MakeRecvPacket链，明确旧测试何处失败、修复后何处通过；不只用Python镜像或静态字符串断言。

- 已持久化旧能力+相同受信key+新文件能力→有界刷新/正确请求00c00862及41900004或40900004，Mac真实parser/grant兼容。
- 聊天/文件EC交替不能把已确认legacy suite错误降回子集；真实能力撤销不能被简单OR掩盖。
- 未认证声明、异key、来源不符、迟到回复、取消、offer过期不扩大授权或复活旧操作；查询不可无限重试。
- 日志满、写盘失败、跨启动导出及未知字段过滤不影响业务，能看出查询失败/本地I/O/对端EOF/主动取消等阶段区别。

## 交付和下一owner

执行接收回执、实现进展、最终完整SHA、PR链接、实际本地命令/退出码、精确CI、剩余项，请反馈本Issue + 总Issue #116 + D8W PR。不需要用户再提供文件、执行命令、重启或试传。

下一Windows完成W1/W2/W3汇总→Mac审实际生产代码/日志合同/精确CI→接收后固定最终双端同批材料/实际路径hash→协调一次合成gui900及同offer/requestpacket两端日志。当前历史实体FAIL与后续NOT_RUN保持；已审PR126不等于Windows本任务已完成。
