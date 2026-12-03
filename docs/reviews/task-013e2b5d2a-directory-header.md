# B5D2A 目录接收前置：原parser有界头部入口

标识 `Tinkerzyx/Lan_Trans::13E2B5D2A::WINDOWS-REVIEW`。
完整base为Windows D1W 86843fd2d310ef47dc9d61b161c92d65214a0ce4（PR106）；其父D1 214e83d7cb427658060fdab037240479ace6ec09已正式接收，CI46690587958双端全steps成功。D1W本轮Mac STATIC_PASS，精确CI46694210354终态另见GitHub回执；未用父CI或本地结果替代新head。

D1W核验：精确contents API导出七文件到隔离临时目录，核实际MakeDirHeader/原DecodeDirEntry及header-only CLI/CI接线。固定fixture SHA256 084ff9f2c35b1b219b612c33fcefbbca0bc754ec93f5e1357d07def4cff52543；独立Python退出0。普通git fetch卡住，停止本次已定位fetch进程；以GitData tree/commit元数据与七blob在临时index重建，write-tree及完整commit SHA相同，再建立独立remote ref；原工作区未覆盖。新分支直接基于这个精确Windows提交，未cherry-pick改写或混入Windows旧工作区内容。Mac没运行Windows生成器；eight headers不等于目录树流。

新增288字节固定宽度LT_ICDirectoryHeader及LT_ICDirectoryHeaderRead，输入显式字节长度。纯本地inspection：四hex字节长度包含自身、末冒号、8192上限、UTF8及NUL检查；扫描原双冒号转义的name边界，完整hex数字/溢出、attr uint32/type1/2/3、dir/return size0、return名dot；拒绝raw路径分隔符，原parser转换后的普通name仍过现LT_FName。保留原冒号映射为下划线行为。时间等extension保持原parser uint32限制，重复mtime拒绝。数字语法守卫不代替原parser；实际类型/name/size解析仍调用原MessageCenter.parseAttachmentBuffer，并核其返回。成功填一次结果，失败输出全零。

不调用RecvFile.openHandle，不开socket/Store，不授权offer、不修改FileWire旧single-regular contract。不处理流拼接/层级/文件体/目录落盘，也不自动启用目录能力；只有本地typed header边界已实现。size保留完整UInt64，runtime目录字节/条目/深度预算留D2B落地。mtime受原实现uint32限制，不虚称全64时间支持。

DirectoryReuseTests扩展：原Mac实际IPC输出每条header同时走新入口并与原parser一致；读取版本控制的八个实际Windowsheader核structsize/type/size/attr/mtime，所有逐字节截断都失败且输出全零。另测路径/错误类型/非零dirsize/错误return/数字尾垃圾/溢出/重复mtime/UTF8/NUL/超限/错误长度拒绝、原冒号与4GiB+1兼容。C11核尺寸288及name offset32，PackageTests核生产符号。此为目录头互通，不冒称Windows实际SendDirFile树流/落盘完成。

最终命令结果见handoff末节。用户三项tests/files原有修改保持不stage，原92源/Windows产品/版本0.3.4不动，无生产Store/用户客户端/当前LAN/用户文件操作。

Windows审本地C ABI/原parser复用与完整输入guard、原Mac和实际Windowsfixture证据边界、生产无目录激活、精确head双端全steps；Issue与PR双处回执标识/完整SHA/结论/阻塞项/检查/CI。无需用户操作，不重复D1W，不合并关闭发行。

接收后Mac D2B：复用此入口接逐段目录流状态，root/child/return与文件body分界、budget/EOF/取消，先headless测试再checked接收/不覆盖临时目录提交和UI保存。D3复用目录发送、D4双向互测，再图片/实体/12E2/13F。B4F现场补证和历史准备态/last-card保留。
