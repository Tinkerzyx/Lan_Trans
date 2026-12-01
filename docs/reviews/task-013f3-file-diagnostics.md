# 13F3-D1 文件共用失败诊断

关联Issue116，前运行构建2ae7981c097b6f8d34f9ea0022d49ca7640734e9，现场不替换、不重发。JSON与DMG同错扩大为普通附件共用链路；ZIP不能选另列，图片未测。本分支提供原因观察能力，不宣称已找到或修复实体根因。

## 实现

CorePeerDirectory在原有checked context能力修订/停止点发固定枚举：公钥拒绝/能力变化、endpoint变化、peer EXIT、45秒expiry、presence恢复/options/profile变化。不修改触发条件、revision、stop/join、pin/key或签名检查。

MacFiles Host增加内部默认空diagnostic(uint32)接缝，legacy不额外输出；原核CoreFileHost拥有8个固定UInt32饱和计数：request accepted/complete/authorized/rejected、发送正文开始、失败/发送/保存终态。worker只在既有节点递增，控制tick取增量，通过原host diagnostic队列转发数字；stop在engine join后再取残留。无原始请求/密钥/路径/名字/IP或内容，数组及Swift白名单固定有界；不跨公开C ABI暴露STL或新增网络格式。

Swift按固定类别饱和累加，现有“诊断详情”显示连接撤销及请求分类，普通presence诊断不能覆盖已存分类。请求拒绝保留不终止grant的原行为，无为通过测试而放宽策略。正文开始计数指发送端开始向socket输出文件payload，不等于对端正确落盘。

当非零checked context带活动卡被撤销时，在原有清卡/旧操作失效之前，保留一条不可操作的上下文终止提示。旧卡仍清除、旧binding拒绝，避免保留重用ID卡导致动作重新绑定；提示不声称具体根因已知。此为可观测性修正，不让失败传输自动续传。

普通文件选择窗口明确allowedContentTypes=[]及treatsFilePackagesAsDirectories=false，保留普通文件选择/上下文快照。源码原先没有ZIP白名单排除；本改变只确保不会沿用类型限制，尚不证明用户ZIP无法选中的根因或解决，需未来合成ZIP定向检查。

## 验证与边界

core Host测试核无效枚举不记录、正确计数/取后清零、cancel后不新增；PresenceTests核expiry恰一次、重复tick不新增。原核Swift独立peer套件在真实认证/负向/正文/终态之后读公开诊断，核授权/拒绝/正文类别存在且不包含临时路径或附件名；原绑定替换测试核旧卡清除但终止提示保留，旧操作拒绝/新重用ID隔离不变。原文件/目录/图片/聊天全回归保留。

实际完整命令/结果见handoff末节。最终SHA集中双端CI与Windows审阅另核，不拿旧SHA通过替代。不修改用户三项tests/files既有改动，不改版本，不替换运行中的固定客户端；失效诊断不是旧现场的追溯记录。

## 下一owner与明确交接

标识Tinkerzyx/Lan_Trans::13F3-D1::WINDOWS-REVIEW，Windows先审代码/诊断边界/最终SHA CI，无新实机发送或编码要求。接收后Mac协调单独可追溯诊断包及操作卡，用户确认时才以一份固定合成文件执行一次最小复测，失败立即保留诊断分类/阶段。不要要求原JSON/DMG内容，不继续现场矩阵，不以独立peer代替实体根因。若请求未接入但context撤销计数变化，按原因分支定位；若请求完整后被拒，审认证合同；若授权通过后正文中断，查源/流/网络终态。F2仍FAIL，其余矩阵NOT_RUN，不合并关闭发行。
