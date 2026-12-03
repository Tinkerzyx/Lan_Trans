# 13F3-D3 公告编码位导致文件上下文误撤销

关联Issue116，修复base为D2资料2304d34b0145501edc2e1b2be64632f28814596b，产品前代码e37f93dfc1ff1092102ada4d9911a27745e34f32。现场诊断包失败后Mac直接观察context终止提示，诊断为file_context_options_changed=19，未显示任何请求/授权/正文分类；状态3、admitted104/dropped0。没有发送前B快照，19是进程累计次数，不把19次全归为一次文件；尚未取得每次options差值。

## 可确定的兼容缺陷

Windows upstream/mainwin.cpp HostStatus不含IPMSG_UTF8OPT；mainwinmsg.cpp对收到CAPUTF8的主机回复ANSENTRY时在同HostStatus上加IPMSG_UTF8OPT=0x00800000。这是当前报文的文字编码标记，并非文件加密或对端身份变更。Mac DiscoveryWire正确保留原options供解码和观察，但PeerDirectory原先按完整options比较能力修订，故同一endpoint/key/文件能力的广播与回复交替可触发stopFilesOnQueue，终止活动授权/连接并清卡。

新增隔离PresenceTests在真实checked活动offer、固定身份端点/资料下24次交替0x03640001与0x03e40003。修复前链接原已审库，确定失败于revision必须保持断言（/tmp/f3-utf8-before.log）；只变编码位就能触发错误。现场options撤销计数与此路径一致，但未采原帧，因此本修复是有证据的同症状兼容缺陷修正，不能宣称现场其他触发因素已全部排除。

## 最小修复

仅在PeerDirectory“是否修订能力”的options差值比较中排除0x00800000。原presence.options原样保留，解码/网络格式不变；其他所有options、profile、endpoint、公钥、EXIT、offline检查保留。不是忽略所有公告变化，也没有放宽CAPFILEENC/IPDict/签名/grant要求或延长超时。

修复后24次交替必须保持原revision/context，活动offer outbound lease仍可发送；真实CAPFILEENC下降必须使新checked context失效、推进revision；原45秒expiry/旧命令拒绝保持。完整core/实际Swift文件目录图片/认证负向/诊断隐私/chat回归保留。

## 验证与交接

完整check-original-core-integration.sh退出0（/tmp/f3-utf8-full.log）；追加outbound lease断言后定向clang++编译PresenceTests并运行退出0（/tmp/f3-utf8-presence-final.log）。production原核default构建、PackageTests、离线窗口退出0（/tmp/f3-utf8-production.log、package.log、window.log）。命令/结果见handoff。现场程序未替换、未重发、未读取用户文件或抓包；用户三项tests/files未提交，版本不变。

交接Tinkerzyx/Lan_Trans::13F3-D3::UTF8-OPTION-FIX，对象Windows审阅端。请核Windows HostStatus/ANSENTRY原语义、原UTF8位与能力位区别、最小比较改动和真实能力下降/expiry保留，核最终完整SHA集中双端CI全部steps，在Issue116及本PR双处回完整SHA/结论/实际范围/精确CI。接收后Mac固定新修复包与单份合成复测卡，用户无需现在再试。旧现场故障和ZIP选择问题保持，未称实体修复通过，不合并关闭发行。
