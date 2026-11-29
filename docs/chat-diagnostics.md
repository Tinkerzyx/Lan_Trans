# CHAT DEV 阶段诊断与受控恢复

任务 9 沿用任务 7 的加密/信任/固定端点和任务 8 已接收的一次实机文本往返，不改变线协议或 Windows 产品。旧报告 rejected=12/22 没有逐包证据，保持原值，不按新分类追溯或推测。

## 阶段和状态命令

程序阶段依次为 `startup`、`storage`、`socket`、`discovery`、`key_exchange`、`await_trust`、`ready`、`exiting`。`current_stage` 是保存时阶段，最终通常为 exiting；`exit_from_stage` 保留结束前所在阶段，`last_success_stage` 是已完成的最远阶段（尚无成功阶段时为 none），`ever_ready` 只表示本进程曾就绪。各 `stage_<name>_ms` 为单调时钟耗时，合计等于保存前的 `elapsed_ms`，不包含随后磁盘保存耗时。

`/status` 显示当前/最后成功阶段、接收/送达/待发/超时、数据报总数和主要原因计数；只读取会话快照，不消费事件、申请包号或改变信任。正常循环仍独立推进单调时钟和重试。等待首次确认时 `/status`、`/help` 和未知斜杠命令不会被当成拒绝或同意；只有明确 `yes` 才接受。`/help` 说明退出、资源和恢复范围。

空行不调用 Send，不占包号；共享 ABI 仍允许空 BODY。终端超过 16384 字节的行只提示一次，丢弃到换行后恢复输入，不终止 READY 会话；严格 UTF-8/NUL 检查继续生效。无效文本可重输。正文显示替换 ASCII 控制字节及 Unicode C1 控制字符，保留 LF/TAB，不输出原始 ESC/CSI 控制序列。斜杠开头保留给命令。

READY 前 `/quit` 保持派发端修正：`quit_before_ready`、退出 3。READY 后 `/quit` 退出 0；取消/EOF 为 130；未就绪到期退出 3；曾就绪到期可为 0，但仍不能仅凭 READY/退出 0 声称双方完成聊天。

## report.txt schema_version=2

原 key=value 格式和 discovery/key_exchange/trust、verified_incoming/correct_receipts、pending/timeouts/conflicts/errors、windows_ui 等字段保留。新增：

| 字段 | 含义 |
| --- | --- |
| schema_version | 当前为 2；旧报告无此字段，按旧含义读取 |
| report_complete | 启动快照为 0，最终完整保存为 1；还需核对程序/launcher 退出码 |
| current_stage / exit_from_stage / last_success_stage / ever_ready | 当前、结束前、最后成功阶段及本轮是否就绪 |
| stage_*_ms / elapsed_ms | 单调时钟的阶段与总耗时 |
| error_code | 固定错误枚举，无攻击者文本、路径或 SDK 错误串 |
| datagrams_received / accepted / ignored / rejected | 每个成功 recvmsg 数据报只分类一次；后三项总和等于 received |
| packet.<reason> | 下表互斥原因；所有 packet.* 之和等于 datagrams_received |
| rejected | schema 2 等于 datagrams_rejected；不再混合后台流量与共享 API 拒绝计数 |
| chat_api_rejected | 共享状态机旧拒绝计数，只是数据报中的子集；不能与 rejected 相加 |
| send_errors / receive_errors | 系统 socket 发送/接收失败次数，不算收到的数据报 |
| input_empty / input_oversize / input_invalid / input_not_ready / input_send_rejected | 用户输入事件计数，不算数据报 |
| status_requests / help_requests / unknown_command | 命令使用次数，不改变协议消息数 |
| diagnostic_events / diagnostic_events_dropped | 最多 32 条事件，满后只累计 dropped |
| event.N | 相对毫秒,阶段,事件种类,固定原因,观察到的长度,公开 v1 模式或 -1,是否选定来源 |

事件种类为 stage/packet/input/system/session/error，不与数据报总数混算。encrypted IP2 的模式始终记 -1，不通过未验签解密内容细分错误。报告不含报文、身份/token、IP、指纹/公钥、私钥、会话密钥或正文；实时 UI 的首次指纹提示和已认证正文显示不写入诊断报告。`windows_ui=not_observed` 不变。

当前分类优先级：接收限流、非目标来源、截断、超限、空包，再处理 framing/协议。长度为 recvmsg 实际观察长度；超过 60001 缓冲的数据报通常只能归为 truncated，不能从截断后的长度声称得知原始包长。系统失败、输入事件和阶段变更不是数据报。

## 数据报原因表

A=接受处理，I=正常忽略，R=拒绝当前不支持/不合法输入；R 不等于恶意攻击结论。

| 原因 | 类别 | 判定依据 |
| --- | --- | --- |
| non_target_source | I | 实际来源不是选定 IPv4:port，不深入解析 |
| receive_rate_limited | I | 全部来源合计每秒超过 200 包，丢弃并短暂退让 |
| truncated / oversize / empty_datagram | R | MSG_TRUNC、未截断但 >60000、长度 0 |
| v1_invalid | R | v1 头或 framing 无法解析 |
| discovery_unsupported / discovery_invalid | R | 已有 discovery decoder 返回不支持/非法 |
| discovery_background | I | 合法退出或通知，不冒充本轮发现完成 |
| discovery_duplicate | I | 已选定同 ID 的重复有效发现 |
| discovery_accepted | A | 首个有效目标身份/现代能力发现 |
| identity_missing / identity_changed | R | 未发现身份/缺失合法身份，或明文身份与选定对端不符 |
| capability_unsupported | R | 发现未声明所需现代加密能力，保持未就绪，不降级 |
| public_request / public_reply | A | 有效公钥请求、首次有效公钥回应（随后仍可能待用户确认） |
| public_duplicate / control_rate_limited | I | 同一公钥重复协商、500ms 内重复公钥请求 |
| public_invalid / public_capability_unsupported | R | 编码/长度/指数/系统导入不合法，或缺所需套件能力 |
| pinned_key_conflict / trust_storage_error | R | 同 ID 公钥冲突，或固定公钥/索引存储不完整/不安全；同时终止会话并给固定错误码 |
| chat_not_ready | R | 未确认可信公钥前收到聊天/回执，不尝试展示正文 |
| chat_received / chat_duplicate / receipt_accepted | A | 已认证新消息、合法重复及重发回执、正确关联回执 |
| receipt_invalid / receipt_unknown_or_late | R | 回执格式不合法，或无当前待发/已超时；旧失败消息不能完成新消息 |
| chat_authentication_failed | R | Open 的统一失败，包括外层/密钥/解密/内层验签，绝不泄漏 padding 细节 |
| chat_semantic_unsupported / chat_identity_mismatch / chat_text_invalid | R | Open 成功后才校验模式/字段/选项、固定身份、UTF-8/正文限制 |
| chat_conflict / chat_resource_limit | R | 同键不同 signed 内容、有限队列/缓存/包号资源不足 |
| chat_internal_error | R | 共享入口的参数/时钟/内存等非网络正常路径失败，保留通用分类 |
| unsupported_mode | R | 已解析的其他明文模式，不把正文显示成文本 |

共享 C ABI 新增 `LT_ChatReceiveEx(..., uint32_t *outcome)`，outcome 可为 NULL；旧 `LT_ChatReceive` 转调它，原返回状态、签名验证、事件行为和拒绝统计不变，原结构布局不变。结果枚举是调用当次结果，不引入隐式可变“最后错误”。认证前仅返回统一 AUTH_FAILURE，只有 Open 完成后才能产生语义/正文分类。新增接口仍无 Apple 类型。

## 固定错误与保存失败

程序用阶段和固定码区分 input_ipv4_invalid/input_duration_invalid、identity_failed/random_failed、socket_create_failed/socket_buffer_failed/socket_bind_failed/socket_select_failed/socket_io_limit、chat_create/status/tick/event/consume_failed、control_packet_exhausted 等。存储区分 storage_unsafe、storage_private_missing/invalid、storage_public_invalid、storage_pin_incomplete/invalid、storage_crypto_failed、storage_io_failed、storage_path_invalid、pinned_key_conflict；不输出原路径、权限详情或私钥材料。

存储/绑定错误不会全写成无法定位的 error。`errors` 保留操作/终止错误累计，system send/receive 子计数可单独核对；它不是数据报数。权限、no-follow、单链接、原子禁止替换和缺失不重生策略不变。

启动先检查能否创建报告，失败即 `REPORT_WRITE_FAILED`、非零，尚不启动真实存储/网络。结束显式 flush/close 并检查保存结果，保存失败覆盖退出结果为 1，给出固定提示，最佳努力记录 report_write_failed/report_complete=0，析构不抛异常。不能仅依赖成功字段，必须核对程序与 launcher 退出状态和完整标记。

launcher.txt 同为 schema_version=2，保留 phase/exit/commit/windows_ui，并增加 reason/error_code/last_success_phase 和 input/build/chat_elapsed_s（shell 秒级时间）。输入非法、构建失败、取消和程序未完成有不同 reason；启动器自己的报告保存失败也明确非零。源码提交由 launcher 记录，原始日志留 build，不上传真实用户材料。

## 恢复策略与实际边界

本机正常退出后重启，同一严格存储的系统公钥不变，同 peer ID 的同一公钥直接固定通过；新进程建立新的有限会话，可再次双向收发。没有删除密钥、重新自动信任或使用测试覆盖参数。

在同一 READY 会话中，对端停止时现有待发最多四次尝试、10 秒失败。失败条目从待发删除，显示提示；对端使用同 ID/公钥/选定端点恢复后，新消息可正常发送/接收，旧失败消息不会自动复活，迟到回执不能完成另一个包。没有背景守护、重新广播扫描或明文降级。

同 ID 换钥始终阻断；端点变化不自动迁移，需要退出后重新选择目标、按既有固定公钥核验。系统收发累计达到 20 次失败会退出，需要重新启动入口；不承诺任意长断线或大量未回执消息下无缝恢复。v1 回执仍未签名，不能据此宣称密码学收件或完整防重放。

## 自动检查

`tools/check-macos-chat.sh` 新增诊断 fake-clock、真正 C11 扩展调用和独立进程测试；原检查保留。覆盖阶段耗时/互斥总数/事件上限、静默发现/交换、存储与绑定固定码、正常忽略/坏包/统一认证失败/未知回执、确认时状态命令、空行/超长行/无效文本后继续、持久公钥重启并重新双向聊天、对端停止/超时/同端点同钥恢复/旧回执隔离、不可写报告和最终保存失败。所有生成密钥/存储/流量仅在自建临时目录/回环；不操作真实用户存储、旧实机日志或受限 Terminal UI。

正常、ASan/UBSan、现有工具链/共享协议/发现/身份/密码学及双平台 CI 的实际命令和结果见本轮 handoff 回执。本轮无需用户重复手动聊天，范围为诊断和上述受控恢复，不是睡眠/换网/长期稳定性或正式产品验收。
