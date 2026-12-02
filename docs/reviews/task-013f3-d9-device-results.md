# 13F3-D9 双向基本文件传输现场结果

运行代码PR128完整 `a0704c63a078da9caefbca19bb38cf3174d801b4`，同批成功CI46846280269 attempt2；材料PR129。用户在2026-12-02明确反馈“本次双向传输文件已经都顺利完成”。Mac agent随后只读核真实窗口、现有脱敏日志及当前进程，并从诊断界面正常导出报告。没有再次发送文件，也没有代用户点击首次信任。

## 已确认的结果

| 方向 | 实际大小 | Mac证据 | 结果与边界 |
| --- | ---: | --- | --- |
| Mac→Windows | 1874 bytes | offer300913195 / requestpacket1796207910；完整请求→授权→正文→发送完成，done1874/error0；UI已发送 | 用户确认对端接收成功；Windows落盘/日志及源目标hash对照待补 |
| Windows→Mac | 1948 bytes | offer1796207926 / requestpacket133367118；保存完成，done1948/error0；UI已保存 | 用户确认成功；两端源目标hash对照待补 |

Mac→Windows实际请求 `0x00c00862`、套件 `0x41900004`、format1，已在生产实例通过原核授权并传完正文；此前被拒绝的同类路径本次通过。Windows→Mac实际 `0x00c00860`、format2(IPDict)，其suite0表示此日志字段不适用，不能据此称明文。不能由本次成功反推所有历史失败都只有一个原因。

Mac PID4351、运行EXE hash ca7a8d15913ff85875ac4458f1d3392a2a28134ce5e86092e37d10c7f21e77b9，与本轮固定材料一致；仍在运行，连接到本轮Windows设备，窗口显示已确认聊天身份。session930A4814-BCA0-4821-9CE4-8A0229916DA9，诊断state3/admitted344/dropped0，accepted/complete/authorized/body/sent/saved各1，无请求拒绝记录。两次传输的native/facade dropped均0；日志ok、memory_evicted0。

实际GUI导出 `build/task13f3-d9-ci/single-test/evidence/mac-posttest-report.txt`，21279bytes/SHA256 c299b1699f1bdca1a4a35798c8ac7a06d76df5f89f2f32fa00829fd151463a29，含sequence1..48；已用文件回读核验存在及记录数。提交的[数字日志](../references/task-013f3-d9-mac-transfers.jsonl)仅保留sequence1..32，包含这两次传输完整阶段；逐字段白名单验证，无文件名、路径、正文、身份或密钥。结构化[结果](../references/task-013f3-d9-device-results.json)保留证据及待补项。未读取或上传实际传输文件内容。

## 验收边界和下一接手方

Windows后续收尾已接收，完整 `c53173f71a10a026aeac6e646404c993de60856f`：[Windows结果](task-013f3-d9-windows-results.md)和21条数字记录的digest已独立核对，两个offer/requestpacket、实际command、完成字节与Mac一致。基本链路结论更新为用户确认且两端原生完成记录关联的PASS。Windows持久记录native1..464连续，但ring累计覆盖336（两次complete时11/28），不能称Windows dropped0；这不影响已落盘的正向完成证据。反向complete记录total0，1948总量来自同offer的body记录，不能要求每个阶段都重复总量。

Windows已核正向接收目标1874bytes/hash40b188cff003e8852975e8206b1f71a1486cc74904d5a1552628494b485cc044。反向已知1948字节候选源hashfc68b95f92e897f87ea9c77e1afb6029ae0709762d44c54c9eed3efe2a9a66cc，原始完整源路径未保留，因此仍仅是候选。Mac未掌握本次源/保存目标的完整路径，不搜索私人目录，源目标严格hash对照继续单列待补，不阻断本次基本PASS或要求重发。

用户接着要求默认自动发现联系人；已进入Issue130的13E2B6实现。下一轮真机先验自动联系人/选择/聊天，再继续[剩余矩阵卡](../tasks/task-013f2-next-matrix.md)。下文原Windows收尾派发文字仅保留为过程记录。

本次是双向基本文件链路成功，现场样本实际1874及1948bytes，与原计划900bytes不同。因此gui900固定样本的源目标哈希验收仍为未覆盖，不预填900/hash相同。用户成功反馈已接收，不要求重复当前两份文件。传输前B未由Mac agent在信任后采集；已有连接前sequence1及连续session日志可定位本次实际阶段，不能补写为事前现场观察。

下一唯一执行对象为Windows agent，按 `Tinkerzyx/Lan_Trans::13F3-D9::WINDOWS-POSTTEST-RECEIPT` 收尾：只读取现有两次操作，正常导出诊断；核当前实例、同offer/requestpacket、实际cached/advertised/selected与request/body/complete阶段、已知接收目标及发送源size/hash；未知路径或另一端hash如实标待补。不要发文件、重启、清缓存或读取/上传用户文件内容。反馈Issue127和PR129，汇总Issue116；Mac收回执后交叉归档。

后续沿原13F操作卡继续：13F2第4项的合成文件矩阵（固定900、空、17字节、中文名、1MiB及连续发送），再第5项目录/不覆盖、第6项四格式图片/普通PNG、第7项取消/恢复/离线重连。只对未覆盖用例安排一次协调测试；同一批二进制无代码修改不重跑CI。正式签名、公证、安装与分发待后续。此记录不合并、关闭或发行；历史失败保留。
