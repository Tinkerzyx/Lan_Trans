# Task143 R5：目录传输完整后保存收尾

用户明确更正本轮结果为FAIL：100%后Mac超时，未保存最终目录。进度不是落盘确认。

## 证据与机制

运行PR146 d3379361c9a57b291b160b17ec2dd37023eefac5同批包；Mac session
4FAA9E03-7D45-4DA0-B751-9AB5F18109E7，offer1796296429/request22473438。
收到done=total=2271714410，终态error5/state7，native/facade dropped0；不是上一轮error13。
数字日志没有rootClosed字段，因此不能单凭字节齐补造现场根标记已到达的观察。

代码确认Mac只在TCP EOF调用directorySink.finish并原子提交；Windows SendFileThread发完进入
complete_wait等接收端关闭，非空目录不能依赖发送端先关。Mac等待期间10秒无I/O超时，reset清理暂存；
Windows把recv>=0作为发送完成，也会把接收方失败后的close显示为发送完成。这不代表Mac保存成功。

## 修正

复用原目录Stream已验证的rootClosed，在当前feed完整解析根结束标记后核expected总量、
文件/目录句柄、fsync和exclusive rename，成功后才发state5并关闭连接。未知FS0也必须根闭合。
不以done==total提前成功；不改认证/CTR/协议/路径/重复检查。同一feed内root后尾随字节仍拒绝，
完整root是原协议终止界线，不再等待对端EOF。早EOF仍失败并清理，写盘或目标冲突也不报已保存。

独立加密DirectoryOracle正常树发完后改为保持TCP打开，等待Mac主动关闭；Swift要求保存完成、
内容一致且对端确实观察到关闭，再推进下项。该测试直接覆盖实际Windows收尾方式，原EOF/取消/
上下文/不覆盖/四图等回归保持。

## 气泡信息

参考Windows app/Program.cs的FormatBytes和transfer描述：自动使用B/KB/MB/GB/TB，
状态行与进度行分开；进度为已传/固定总量/百分比，未知总量不编造百分比。
正文齐且仍state3显示“正在完成保存”，只有state5才“已保存”；失败100%仍显示错误，
发送完成继续保留“无对方落盘确认”语义。没有新增未经兼容设计的网络落盘ACK。

本地实际命令/结果和负例证明见handoff及本PR回执。当前用户失败实例和日志保持，未换包/重传，
Windows同次发送端核对任务已发143#7376879066。原R5.1保持FAIL，修后真实目录仍待固定同批包复测。
