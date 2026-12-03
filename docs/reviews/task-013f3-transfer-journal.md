# 13F3-D8 文件传输日志与真实 Windows 请求复现

## 结论与现场边界

Windows PR125完整 `894c974b2550e7e2b57cf0328c473a8d63375766` 的成功CI `46825203972` 两端均成功。其真实生产ResolveMsg/ResolveDictMsg/CheckVerify证明：已知同key的旧PubKey capability40500004经Serialize/DeSerialize恢复后，即使验证带新EC65920006的消息，旧legacy缓存仍可不刷新。真实MakeRecvPacket链在此值下产生command00c00062/suite40100004，缺少ENCFILEOPT及packet-IV/正文key字段。

Mac本增量将该PR公开TEST fixture按原blob逐字节复制到tests/protocol/windows-request-branch-reference.txt，并用仅测试archive的入口调用**同一个生产request解析函数**：原base64/hex ×60/62四请求、新fresh/fresh-hex均通过真实Mac解析及LT_FGrantAuthorize，一次消费后第二次授权被拒；stale-key/stale-presence/noUTF8均outer拒绝。测试另核stale-key实际观测command/suite/packet。没有Python镜像谓词替代Mac解析，没有真实用户请求/文件/私钥采集。fixture由公开合成keys产生，可随代码共享。

这确认Windows有确定的旧能力缓存兼容缺陷，且能在Mac复现相同阶段；现场用户给的accepted2/complete2/rejected2/failed1仍缺本次实际command/suite与Windows进程内cache值，不断言唯一现场根因。既往Mac声明遗漏/UTF8误撤销是另外已修缺陷。当前运行包仍D5，PR124的细分诊断已正式接收但尚未切入现场。

## 本版日志合同 schema1

日志不改变网络格式、请求检查、checked/pin/grant或终态。默认启用，用户无需开发工具。Mac“诊断详情”给最近请求定位、最后终态、运行EXE SHA256及最近128条记录，“导出脱敏报告”导出这些记录；底层另在用户Application Support/LanTrans/Diagnostics/file-transfer.jsonl滚动保存，最多两份约256KiB，每个文件0600、目录新建0700，拒绝文件symlink/非regular/非本人owner；重启前写入的记录保留在文件中，但导出会白名单验证磁盘的固定字段并合并内存，保留跨启动最近128条。没有自动上传。

字段：

| 字段 | 含义 |
| --- | --- |
| schema/side/runtime_sha256/session | 版本、观察端mac、运行文件哈希、本地进程随机会话 |
| sequence/time_ms/elapsed_ms | 本地递增序号、Unix毫秒、传输开始后的观察耗时；两端时钟不一定同步 |
| generation/context/transfer | 本端生命周期与传输关联，不能跨端当成相同编号 |
| offer/packet | 网络offer/request packet整数，供两端关联同一次请求，无identity |
| direction | 1本端发送、0本端接收、2动作绑定已失效时未知 |
| stage | session_start/prepare/command/context_revoked/disconnect/native/file_event固定枚举 |
| options/crypto/flags/revision | 本端观察到的对端能力及revision，不是对端实际缓存值 |
| command/suite/format | 本次请求实际命令、CBC套件；format1 legacy，2 IPDict（suite0不适用），0未取得 |
| category/error/result/state/operation | 固定阶段、原错误、准备或用户动作结果 |
| done/total | 阶段时已处理/预期字节；目录total可随真实流增长，不写文件名 |
| dropped/facade_dropped/memory_evicted | 原核trace ring覆盖、Facade压力丢弃、界面日志覆盖计数 |

类别0接入、1完整请求、2认证授权、3拒绝、4正文开始、5失败、6发送完成、7保存完成、8外层、9编码、10RSA、11CBC、12签名、13请求字段、14授权条件；101等待发送、102等待保存、103开始传输（不逐chunk记录）、104/105完成、106取消、107失败、108拒收；201未授权TCP接入（error1无offer/2当前接收/3端点不符）、202请求不完整时socket关闭（error0为EOF，否则errno）。context_revoked类别301密钥拒绝/302密钥能力变化/303端点变化/304退出/305过期/306恢复/307能力变化/308资料变化。

原文件错误1源/参数、2连接或I/O、3协议/授权、4落盘、5超时、6源改变、7不支持、8忙、9过大、10图片格式等保留。应结合阶段解释，不仅凭error2归责对端。outer类还含identity/seq/extension，不只flags；命令位缺失且suite40100004时报告“与Windows旧cache反例一致，需Windows本次日志确认”。modern解析失败仍outer，未伪称其内部精确阶段。

Host以128个固定Trace结构有界存储，满时覆盖旧项计数，不因日志满停止传输；Facade日志单独采用较低压力阈值丢弃并累加，保留正常业务事件空间，日志异常不关闭transport；现有业务事件溢出策略保持。Swift白名单重建数字字段，不保留原JSON额外内容，固定stage，不接受路径/名称等键；日志写盘失败只显示固定状态，不改变传输。计数非零时日志可能缺项，不能以“没看到某阶段”当成绝对未发生。

## 后续双端任务

D8W已交Windows：对发送/保存/协商/缓存读取与更新/构造请求/连接/正文/停止补相同数字日志，包括**本端真实hostStatus/keyCapa/selected command/suite**；评估同已认证key安全更新能力的修复，限制重试和offer生命周期，测试未认证/异key/降级拒绝。不能清pin/cache、接受明文或把固定回归通过说成现场恢复。

本端日志与真实向量回归完成后一次集中双端CI/审阅。Windows配套提交可独立离线继续，不逐小项等待云端。最终审阅接收后固定日志包，才安排一次必要的合成样本复测，成功失败均收两端同offer/packet日志；目前不要求用户再次发送、重启或换包。不合并关闭发行。
