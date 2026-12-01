# B5D1 目录迁移：复用核验与实施顺序

标识 `Tinkerzyx/Lan_Trans::13E2B5D1::WINDOWS-REVIEW`。
base完整cf347f15d81adbb4bcb67b64d4ec834f998dcd1e，PR103已正式接收，CI46684546454双端全部steps成功。新head/Issue/PR见发布回执。

## D1 已完成的原实现核验

| 部分 | 当前代码与已核行为 | 后续决策 |
|---|---|---|
| Mac原目录生产者 | upstream/ipmessenger-macos/src/MessageCenter.m 的sendDirectory/sendFileHeader/sendFileData：先根目录记录，递归子项，文件紧接body，最后000B:.:0:3:返回；UTF8字节长度，冒号双写 | 复用遍历/记录格式，接既有加密流输出与取消/完整写入适配；不另造ZIP或私有树协议 |
| Mac原解析器 | 同文件parseAttachmentBuffer:needReadModTime:NO，类型1/2/3，UInt64尺寸，冒号转下划线，斜线规范化；旧download:dir按长度读取并维护层级 | 复用解析和元数据对象，入口先严格帧长度/UTF8/名称/层级检查，输出交当前不覆盖保存层 |
| Mac旧落盘 | RecvFile.m openHandle会移除已有文件/目录；旧download请求是v1明文且路径由字符串拼接 | 不调用旧openHandle/download入口。沿用现有MacFiles descriptor-relative不覆盖/临时目标提交，按目录扩展；不能仅给旧界面按钮接线 |
| 当前文件宿主 | platform/macos/MacFiles.cpp仅接受FA低8位1、普通file offer，固定单文件状态；0x62只对普通文件输出header+body | 复用信任、checked context、原UDP/TCP/CTR、grant、取消/timeout/卡片，扩展目录状态；0x62支持不等于目录支持 |
| 当前便携wire | shared/engine/FileWire.h/cpp明确strict single regular file，HeaderCheck仅低8位1 | 保留旧接口语义；目录检查另用原parser适配，不放宽旧普通文件检查 |
| Windows原目录流 | upstream/ipmsg-master/src/mainwinfile.cpp MakeDirHeader/SendDirFile；recvdlg.cpp DecodeDirEntry/RecvDirFile：4hex长度含自身，regular1/dir2/return3，0x62请求；目录完成依根return，而非仅EOF | 对齐实际生成记录后接入，不用推测的字节向量替代 |
| 已有Windows参考 | tests/protocol/FileOfferReference.h及file-offer-reference.txt有目录FA2，但仅offer元数据；H1/W1的0x62仅普通文件 | D1W单独导出目录记录，不重做W1密码学向量 |

新增tests/ipmsg-core/DirectoryReuseTests.mm，tools/check-ipmsg-core.sh直接编译链接原生产archive，实际调用原sendDirectory（未复制编码器）发临时小树到AF_UNIX socketpair；读原输出，按记录长度划分，调用原parser核两个目录/两个返回/两个文件、中文/表情、empty目录/file、17字节内容。额外原parser核4GiB+1及冒号映射；Windows高低位size/扩展字段形状为明确构造的source-shape示例，不称真实Windows导出。只用IPC无TCP/UDP监听，不调用RecvFile.openHandle、不启动GUI/Store。当前小fixture适合原同步send；不宣称大树短写/取消问题已解决。

## 后续编号和验收门槛

- D1W（Windows）：在现有测试/export框架最小增加**实际MakeDirHeader或等效原生成入口**输出/原DecodeDirEntry核验，交付版本控制fixture、生成命令/实际SHA/证据边界。目录root、nested/empty、0/17字节regular、retparent、UTF8、4GiB+1仅元数据。无需大文件或用户目录；请明确是否真正执行SendDirFile树流，未执行就保持header-only。导出附header长度及body边界说明，不重写一个模拟formatter冒充原实现。若原入口需要较大重构先反馈具体限制，不修改产品协议。
- D2（Mac，D1W字段接收后）：接目录offer/流接收。复用原parser/类型，增加有界目录层级状态与逐段CTR消费，文件body按声明尺寸；根return结束。保存root由用户选择新目标，沿用descriptor-relative临时目标/不覆盖/原checked snapshot；禁止旧openHandle删除行为。先headless独立流与拒绝/取消回归，再UI目录保存。
- D3（Mac）：复用原sendDirectory/formatter的遍历与记录规则，适配当前宿主的加密sink/完整写入/取消与源稳定性检查，避免把原同步send单次返回当完整写入。先普通树+空/嵌套+大文件流边界/取消，再目录选择入口。
- D4（Mac+Windows）：两个方向实际原实现隔离互测；目录落盘逐项/字节/不覆盖/失败清理、断开/重连及context失效。之后才安排用户实体目录联测；图片接入仍另项。

当前没有启用目录功能、没有变更网络协议或生产存储。上述D2/D3是待实施设计，不称已接通。目录大小/进度不能直接等同根FA2 size（原Mac目录size=0）；初版需明确“已接收字节/条目”显示，不能用0当已完成。限深度/条目/总字节应在D2以具体常量和回归落实，不新增生产runtime开关。

## Windows本轮交接

先审本D1源码映射、实际原实现IPC测试与证据边界、精确head双端全steps，标识如上；在本Issue及对应PR双处反馈完整SHA/结论/阻塞项/检查/CI。接收后Windows owner领取D1W，使用独立分支/PR关联本Issue，回执标识 `Tinkerzyx/Lan_Trans::13E2B5D1W::WINDOWS-EXPORT`，完整base/head SHA和具体fixture范围。Mac核向量后执行D2；Windows不负责Mac UI接线。两阶段范围分清，不能把静态PASS当导出完成。

验证：bash tools/check-ipmsg-core.sh退出0（/tmp/b5d1-core.log），含新原目录IPC用例及全原核；diff --check通过。生产源码/原92源/Windows/版本0.3.4不变，仅新测试+检查接线+文档，无需为本增量重复生产app/Swift全套构建，本head云端仍须另核。用户三项tests/files已有改动不动不stage，无当前LAN/用户文件/生产Store操作。历史准备态/last-card/B4F现场补证保留，目录图片/实体互通/12E2/13F未完成；不合并关闭发行。
