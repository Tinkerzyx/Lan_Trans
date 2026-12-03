# 13E2B5C2B2B3B2A 原核文件就绪上下文

交接标识：`Tinkerzyx/Lan_Trans::13E2B5C2B2B3B2A::WINDOWS-REVIEW`。
基线：PR95 `911e5d5bd867cd09da94ccb3cbb4629911e285c7`，Windows正式接收，CI46659414992双端全steps成功。本增量完整SHA及Issue/PR见GitHub交接回执，不能用父CI替代新head。

本分支只完成B3B2A原核公开契约；B3B2B接Swift自动Prepare/真实kind13/失效撤销尚未接入，正式附件仍关闭。复用原TCP绑定、FileLane/Engine及Store密钥，不另造传输协议。

新增48字节C11 `LT_ICFileContext`，字段均固定宽度，路径/peer显式字节长度。FilesPrepare在运行generation与68字节peer有效时返回本地状态0 unavailable /1 ready /2 bind或enable失败，error解释结果。就绪须已确认、在线且端点匹配、host FILE/ENC/IPDict组合、有效revision与legacy40900004子集；不错误要求EC含CTR或flags31。原TCP监听绑定成功且actor再次核对ticket/revision后，才返回进程内不复用的context；重复Prepare稳定。TCP冲突不给token、不关闭UDP/Chat。声明EC与实际EF/认证授权继续分层。

FileCommandInContext在同一个directory actor事务核对context/ticket/revision后才调用既有文件命令。Save/Reject仍受既有入向pending offer及路径/不覆盖限制；旧raw API不允许向checked lane降级。generation变更/Stop、能力revision（含offline/EXIT/端点/crypto变化）撤销后，旧命令均拒绝，输出transfer清零。能力更新时actor同步撤回已借出文件datagram，停止/加入旧文件runner；Facade下次Prepare清理其借用TCP描述符后可重新绑定，不会在worker仍使用时关fd。旧事件可能已入队，新增本地JSON context十进制字符串用于后续Swift过滤，不更改网络协议。当前没有自动kind13或TCP生命周期的Swift驱动。

回归新增在真实Facade loopback上执行占用端口/实际Windows65920006声明无CTR仍Ready/重复Prepare/有效Offer与Cancel/context元数据/raw降级拒绝/能力撤销/同generation新context恢复/旧Offer Save Cancel Reject及ticket/revision不匹配/EXIT/Stop拒绝。后续既有真实Chat密文回执、最大正文和文件流程继续验证。PresenceTests在确定性45秒时钟上建立checked lane，验证自然离线停止上下文、已借出FILE发送回调不执行并拒绝旧命令，无sleep/EXIT。C11布局和生产包符号同时检查。

验证结果及实际命令见docs/handoff.md本增量。仅隔离TEST Store、临时fixture和loopback，无生产客户端/Store/当前LAN/用户文件操作。三项既有tests/files工作区修改保留且不提交；本分支新增测试独立于这些改动。版本0.3.4、原92源、Windows产品源码不动。

Windows审阅范围：C ABI/生命周期与actor原子性、端口冲突保文字、EC/EF分层、测试覆盖与精确head完整双端CI。在本Issue及对应PR双处反馈标识、完整SHA、结论/阻塞项及CI链接。当前只需静态与云端检查，不需启动生产客户端、重复W1或用户操作。不合并/关闭/发行。

接收后owner=Mac做B3B2B：Swift轮询Prepare并按真实context绑定source/card/actions；撤销时关闭入口并过滤旧context事件。必须处理同generation换context时incoming transfer计数可能重复，不能只按旧transfer去重；当前未激活因此不冒称UI安全接入完成。随后目录/图片迁移、实机文件联测、12E2替换回归/13F。历史准备态/last-card偶发和B4F现场补证保留。
