# 13E2B5D 目录迁移集中验收

标识 `Tinkerzyx/Lan_Trans::13E2B5D::WINDOWS-FINAL-REVIEW`，任务Issue109，汇总PR110。D前完整base cf347f15d81adbb4bcb67b64d4ec834f998dcd1e。最终完整head和精确CI见GitHub发布回执。按用户要求，D1–D4连续开发只做本地相关检查；本次整个D实现和本地交叉核验收口后才加ci:full，集中双端验证和Windows审阅，不合并/发行。

## 完成范围

- D1/D1W：原Mac sendDirectory/formatter/parser复用核验；原WindowsMakeDirHeader/DecodeDirEntry实际八头材料。
- D2：原parser有界C头入口、逐段目录流/body/根return/finish、32深度/4096条目/64GiB声明body上限；调用线程局部parser避免交叉控制队列等待。不覆盖目标的descriptor-relative临时目录，完成后RENAME_EXCL提交，失败/取消清理；现checked snapshot、0x62认证、CTR流接收、动态字节进度和保存文件夹入口。
- D3：原sendDirectory遍历和sendFileHeader格式继续使用，staging patch只重定向原方法send；producer是有界1MiB队列、源fd/read/完整写入适配、取消/加入及源变化检查，保留原编码；不造ZIP/私有树协议。普通文件/文件夹选择沿用原LanTrans界面和context source绑定，legacy默认不支持目录，原核图片继续独立关闭。
- D4：真实Windows SendDirFile原遍历/文件IO/TCP捕获66053字节树流，Mac原parser/stream/sink在不同分段逐项落盘并核完整内容；真实Windows原DecodeDirEntry消费Mac原producer394字节流并核树/body。两份固定实际流都有独立Python内容/hash验证，并实际将Windows捕获流接入Mac checked请求/连续CTR/保存的loopback oracle，65575字节body、多chunk/UTF8/empty/zero，以及截断、取消、context撤销、重连恢复和不覆盖检查通过。

## 协作来源与证据

Windows D4W原PR111完整69a53fd1ac55debf5ace8f208c4f261cadd3bcca，base4bdbaa86b5c9bddd0ea42d7c610746dc65442bf6；Mac静态核实际调用/只在测试TU替换正常启动ctor/dtor/独立输出目录/清理范围，独立Python核两份流和manifest。以cherry-pick集成为8b301cceeb6fa49734477b6c073da057e41f441c，八个文件blob与原提交逐项相同，不合并Windows PR或改写原实现。目录fixture文本SHA256 213d3c425a6056030d8ec0089ca6afff49a32721dd521b58aa937342463a1db7；stream342122582c7082d460e38a7f59671de1fae7e3fb834b94ac3c4524f2bfafa945；manifest68ee52d64a5b411b6f138f4e3fed810bafc29870d4337a83b22f437135c9f46f。Macstream3497aded817b265c8f39020f906c99b28dc9282908096b4324fcb05aa5232ee8。

Mac文件a:b.bin沿原formatter编码a::b.bin：Windows原ConvertShareMsgEscape实测成为a;b.bin，Mac原parser为a_b.bin；5字节body相同。保留原端侧命名行为，不能假定规范化路径相同。固定fixture说明分别见tests/protocol/macos-directory-stream-reference.md与D4W说明。

## 验证与实际边界

本地完整core/Swift/Python实际加密目录双向、原生产者及Sink、旧checked单文件/H1/聊天回归通过；新D4只换为实际Windows捕获流，再定向编译Sink/Swift并运行真实peer通过（/tmp/d4-live.log）。Windows本地export-directory-stream.ps1和export-crypto.ps1通过由Windows回执提供，Mac没有冒称运行Windows编码器。新组合head必须由最终ci:full重跑所有双端steps，不借旧head或工作区测试替代。

生产app/PackageTests/离线窗口、legacy app/files/images已在D3实现完成后本地通过（handoff含命令/日志）；D4只加测试/向量/工具及文档，不重编无修改的产品包。用户tests/files三项既有改动保持不提交，legacy本地工作区结果与干净CI分开。原92源/Windows产品/版本0.3.4不变。原Mac修改以两个stage patch在Git和开发包保留。

以下仍不属于完成结论：Windows RecvDirFile真实目录落盘、Windows完整签名/CTR目录请求协商与这份Mac树流的同次链路、物理双机/GUI权限/IME/断电持久性、强制Windows原send部分头写/背压。Mac目录接收是实际checked CTR loopback，Windows输出捕获是CTR前明文；不是一次真实Windows产品客户端到Mac产品客户端的实体会话。首次目录主要保留树与文件内容，未恢复远端权限/时间。实体目录互通仍留现场/12E2验收；图片另阶段，B4F及历史准备态/last-card偶发不因本次通过关闭。

## 集中交接

对象Windows审阅端，审整个D从base到最终head：原实现复用/源fd及有界队列/取消、checked context和grant认证不降级、目录状态/保存不覆盖/失败清理、源与合成测试边界、实际Win/Mac输出交叉证据、生产/TEST隔离和main/手动/ci:full门控。请在Issue109和PR110双处反馈标识、完整head SHA、结论/阻塞项、实际检查及精确CI链接，并核双端全部steps。允许对整个D修复后重跑最终SHA，不再恢复逐子步骤等待。

接收后Mac推进下一大分支E（图片迁移，沿用现界面及已有图片模块），先复用已有类型意图/保存预览与实际Windows协议材料，再实现原核入口；整个E收口才集中双端验证。实体互通/B4F/12E2/13F后续，不自动合并关闭发行，无当前用户手动操作要求。
