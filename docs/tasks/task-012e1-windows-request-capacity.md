# 12E1：Windows接收请求容量修复

状态：已派发给Windows Agent。输入为204a128的[专项分析](../reviews/task-012e-windows-crash-analysis.md)。本轮修Windows应用原生引擎，不涉及Windows操作系统更新，也不修改Mac生产代码。

修复StartRecvFile中midbuf/tcpbuf容量与MakeEncryptMsg/MakeMsg输出合同不一致的问题。先核对编码及完整请求的最大输出（含头/分隔符/终止符），选用满足合同且有界的存储；检查失败时正常报错。不能仅靠截断请求、关闭栈保护、移除签名或强制Base64回避容量问题。

补隔离的生产请求构造回归：合法Base64与Hex、空文件/自建900字节JSON对应的请求、已有公钥能力状态。区分请求长度与文件内容大小；旧容量通过安全的容量合同检查证明不足，不以制造实际栈破坏为验收条件。测试不使用用户文件或访问外部设备；在既有获准CI执行，本地限制继续保留。不扩展采集现场转储或修改信任存储。

提交修复、测试、精确CI与docs/reviews/task-012e1-windows-request-capacity.md回执。记录构造是否成功、编码/尺寸/输出边界和未测项；用户现场的唯一破坏点仍未锁定，不把容量缺陷修复写成全部根因已确认。同步Mac Agent后合流，不提前重跑现场测试或12F。
