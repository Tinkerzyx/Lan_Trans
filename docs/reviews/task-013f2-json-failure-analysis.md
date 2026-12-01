# 13F2 JSON保存失败：Mac侧分析

故障Issue116，运行review SHA 2ae7981c097b6f8d34f9ea0022d49ca7640734e9 / CI checkout e0607bf132aaca5bd3343311afed5f72a02de5b3（同tree）。本轮仅只读现有证据、源码与隔离离线测试，不修改/替换运行客户端，不重发。

## 已证事实与缺证

用户报告：Mac附件等待卡→Windows收到通知→Windows选保存位置→通用中断/拒绝提示→Mac卡片消失。Windows现有UI独立补证为profiles.json与settings.json两条失败卡，显示0.0/0.9KB与0.0/0.1KB；确切原字节数/hash/当时保存路径未知，不能填gui-900.json或900字节。预定测试接收区为空，不代表其他位置也无文件。两端当前进程存活、聊天在线/端口仍监听，不能反推失败瞬间所有状态。

Windows提示来自recvdlg.cpp::RecvFileThread未达FS_COMPLETE且没有更具体transferError的兜底文案，无法区分EOF、超时、解析失败等；它不是JSON解析器错误。通知成功只证明附件邀请到达，不证明TCP请求授权/正文开始。请求实际mode/编码/PKT/FI/网络返回值未知。

## Mac可明确解释的链路

1. CorePeerDirectory.controlPacket将presence options、name、host、地址/端口、online任一变化视为能力修订；updateCapabilities增加cap_revision并stopFilesOnQueue，旧文件lane/engine销毁，活动源fd/连接/授权随之释放。
2. presence tick也会在45秒无符合presence更新时置offline并推进revision。聊天身份lane可以继续存在；随后新的ENTRY/Prepare可重新建立文件上下文，所以失败后“聊天仍在线、TCP还监听”不排除中间撤销/重建。
3. OriginalCoreTransport.refreshFiles发现source/context变化，会清fileEvents并发kind13；ChatModel对非零context变化clearPreviews及files.removeAll。因此发送卡片会直接消失，而不是保留失败原因。这是已确认的可观测性缺口；不能用无卡片推断用户未操作或发送成功。
4. 单独的文件源不存在、授权签名/编码不合法或文件runner终态失败通常走state7事件，不直接走清除整个附件列表的路径。故“文件上下文被撤销/替换”是优先排查方向；仍可能存在未保存的中间UI操作，尚不能凭现象确定具体触发原因。

## 隔离核验

实际执行build/ipmsg-core/presence-test退出0（/tmp/f2-presence-audit.log）。现有确定性时钟测试证实45000/45001边界、offline修订、旧checked命令与outbound租约拒绝、旧context消失、新ENTRY建立新revision；没有等待45秒或向用户LAN发包。它证明实现确有该撤销路径，不证明现场必定触发了它。此前E测试peer需要固定资料/在线通知的经验也只能作为排查线索，不作实体根因证据。

## 下一项Mac工程任务（13F3-D1）

先补最小原因诊断与离线回归，再决定修复范围，保持checked保护：

- 对文件context生命周期记录有界分类计数/最近原因：peer_exit、presence_expired、presence_options_changed、presence_profile_changed、endpoint_changed、crypto_changed_or_rejected、explicit_stop；标记旧context/newcontext及活动transfer数量。只记录局部数字/枚举，不含IP、显示名、路径、文件内容、密钥或原始网络帧。
- 对文件runner记录请求已接入/认证通过或拒绝/正文开始/终态错误的分类和计数，区分收到请求之前context撤销与认证解析拒绝。沿现有诊断读取入口呈现，不自动上传，不扩展网络协议或运行时测试身份。
- 确定性回归分别模拟合法相同presence、只变资料、必要能力下降、45秒expiry、endpoint/key变化；活动offer场景核撤销原因并保持旧snapshot拒绝，不为了过测试忽略revision或跳过身份/签名。
- 检查卡片保留方案：失效卡可显示“连接信息已变化，原传输已终止”，必须同时禁用旧操作并按完整context区分重用transfer ID，不能仅把files.removeAll删掉造成旧操作重新绑定。其实现/测试与原因诊断一并审阅，不能只做文案掩盖传输中断。
- 只有捕获分类原因并匹配实际Windows行为后，才判断是否存在过宽的无害资料修订，或实际请求格式/授权缺口；不预先改45秒时限、忽略能力/端点变化或归咎JSON内容。

D1可以先在Mac本机隔离开发，不需要用户继续发送或提供原JSON内容。收口后在同故障Issue116提交完整SHA、本地检查/限制及集中双端CI和Windows复审；新包需单独可追溯清单。任何新的实机复测要先明确合成样本、用户可配合及当前端点，只跑一次最小用例。现场F2维持FAIL，其余矩阵NOT_RUN，不合并关闭发行。
