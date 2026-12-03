# B3B2B3 checked入向与跨队列窗口回归

交接标识 `Tinkerzyx/Lan_Trans::13E2B5C2B2B3B2B3::WINDOWS-REVIEW`。
base完整22dd254375114bc62a0e0b42ff08277d701f8ed3（PR101正式接收，CI46678768090双端全steps成功）。新完整SHA/Issue/PR见发布回执。

本轮补前两增量明确保留的live窗口证据，不增加生产网络实现。独立Python FileOracle发送额外四个已签名加密真实附件：checked Reject、checked Save、留在原核队列的旧context offer、新context复用入向ID的Save。TCP保存仍核真实0x60请求/UID/offer/file/offset与密钥，按真实请求packet连续CTR逐字节发送；Swift核保存17字节online-save-data!，未经授权不得建立TCP。旧TEST raw两次保存与新checked两次保存独立计数，最终需4保存/8入向stage均完成。

Swift真实adapter/model测试：TCP被占用且Prepare BUSY7期间发conflict text receipt并等待实际密文重试/回执，确认文字送达但文件仍不就绪。之后实际自动checked Ready，Reject state8，Save state5且字节一致。只有TEST编译可暂停adapter drain，不暂停native pump/directory；实际旧附件入Facade队列后，helper只读head确认context、不pop该file_event。对端撤销能力，io refresh停止旧context，主队列随后撤销清卡。恢复同native generation新context后再恢复drain，旧原核事件被真实过滤且不生成卡。

旧context收到的首个incoming ID与新context首个incoming ID真实相等（CoreFileHost计数重置），binding.context不同。旧显示卡panel/直接Save不能授权新offer，目标不存在；新卡checked Save成功并核同17字节。不会仅用模型合成ID用例替代该路径。

回调窗口：对旧context pending卡提交超长path的真实adapter Save，产生ARGUMENT失败completion，TEST helper延迟交付（不改result）。同卡随后有效checked Save成功。新context新Offer提交、暂停drain保持submitting时交付旧失败和其它held completion，模型不得清新submitting或设置旧错误；再恢复drain接收新Offer/Cancel。此helper仅控制已产生的真实回调交付，生产行为不变。

生产唯一改动是把原有DispatchQueue.main.async文件completion提取为等价deliverFileCompletion，测试编译内部可暂存；新增pause/queue窥读API和存储均TEST条件内，PackageTests核生产符号缺席。未改协议/认证/授权/密钥/计数算法，无生产runtime身份覆盖。

最终命令及结果见handoff末节。用户三项tests/files原有改动不动不stage，原92源/Windows产品/版本0.3.4保持，无生产Store/客户端/当前LAN/用户文件操作。范围是隔离loopback实证，不能视为Windows实体互通、GUI权限/IME或长期偶发问题关闭。

Windows审独立oracle非产品codec、实际checked API链、入向ID复用/旧事件不pop证据、晚到错误回调及生产TEST隔离、精确head双端全steps。Issue及PR双处反馈标识/完整SHA/结论/阻塞项/实际检查/CI。无需用户配合或重复W1。不合并关闭发行。

接收后Mac继续B5D1目录迁移：先核可复用原核/既有Mac文件夹接口与Windows实际on-wire测试、制定并落实最小接入范围；复用现有模块优先，不另造协议。其后目录/图片实现及回归、实机文件互通、12E2替换回归/13F。B4F现场补证、历史准备态/last-card偶发保持，不因本轮成功宣称根因修复。
