# 13E2B5E 图片迁移集中验收

整个E统一PR112，基于已接收D b76149b6e7c593fc86bd0f21850af1421b695ddc。最终SHA/精确CI以GitHub交接为准。沿用LanTrans图片按钮、保存卡片和预览，不恢复原IPMessenger窗口。

## 实现与复用

原核FileCommand新增operation5图片offer，UTF8显式字节长度、固定宽ID和operation1同样路径/新transfer规则；checked snapshot/ticket/revision/context校验、低63ID唯一分配与raw入口不能操作checked上下文的约束不变。CoreFileLane将5路由到已有MacFiles ImageOffer；复用LT_FImageValid、原FA1000001、0x60认证请求及连续CTR，不造图片网络协议。普通文件与目录入口不受影响，Windows产品源及原Mac92源不变。

Swift显式offerImage(source binding)复用offerFile原上下文校验；异步图片预览之前捕获不可变source，回调和命令完成核同一source，拒绝同UI generation更换context后旧选图。旧SessionTransport的operation5不改。原核supportsImageSend启用，真实按钮走现ImagePreviewService内容/扩展一致、非空≤50MiB、尺寸/帧数/解码读取预算与小缩略图缓存。native验证元数据不宣称解码图片；接收未知内容可保存为文件，解码失败显示预览说明，不回滚已成功保存的文件。

## 本地隔离证据

原核Swift/Python集成新增ImageIO生成真实PNG/JPEG/GIF/BMP，独立peer signed/encrypted offer→0x60请求→连续CTR七字节分段，显式Save前无预览，落盘逐字节相等并等现受限预览。真实sendImage界面模型路径对四格式各base64/hex认证请求，独立解密所有正文并核一次grant用完后重放拒绝。假.png接收保存成功但无预览；截断、活动取消、context撤销均不留目标或.LanTrans临时文件；恢复后可继续图片发送。UI空文件/50MiB+1稀疏文件/假内容在offer前拒绝。已有普通单文件、目录真实流/checked恢复与聊天回归同时运行。

ImageModelTests确定性延迟回调验证同generation更换context不发送、当前绑定只走显式image API，以及断连/关闭晚回调、无自动预览、缓存淘汰。生产包、离线窗口和完整集成实际命令/结果见handoff末节。

## 边界与交接

独立Python协议实现是回环对端，不称实际Windows图片客户端或物理双机已验收。图片仍沿用legacy CTR，无新增正文MAC。文件元数据验证和UI内容解码分层，预览后源文件在命令打开前被替换不提供跨层同一inode保证；现发送fd/stat检测打开后的源变化。远端保存后用户替换目标、强对抗本地文件系统与断电持久性不作额外保证。实体GUI权限/IME、B4F、12E2/13F与历史偶发仍后续，不合并关闭发行。

标识Tinkerzyx/Lan_Trans::13E2B5E::WINDOWS-FINAL-REVIEW。Windows审整个E base..最终SHA，重点原协议/已有模块复用、operation5路径/transfer/checked gate、异步source和预览隔离、原核能力启用、独立peer真实证据/失败清理与生产TEST隔离；核最终SHA ci:full双端全部steps。反馈PR112及关联Issue双处，携带标识、完整SHA、结论/阻塞项、实际范围和精确CI。接收后Mac继续整体现场验收与收口安排；无需对端中间编码，不自动合并发行。
