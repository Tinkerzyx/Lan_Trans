# 12E2：Mac文件请求编码兼容修复

状态：已明确由本Mac开发端负责，待执行；与Windows的12E1职责分开。源码核对基线204a128，目标platform/macos/MacFiles.cpp::parseLegacyRequest。

当前函数要求封装能力恰为0x41900004，并对三个字段只用Base64解码。因此容量修好的Windows若发送合法Hex编码，Mac仍会拒绝。此为已确认的兼容范围缺口，不是Windows栈损坏的根因证明。

按现有Windows协议合同识别已支持密码套件中的编码位，严格区分Base64和Hex并做有界解码；不接受未知套件或自动猜测编码，不放宽现有签名、公钥/身份、填充、offer/FI/时限/一次消费检查。保留Base64回归，扩展实际Mac session与独立合成对端的合法Hex请求检查及非法编码拒绝检查，保留真实C11及适用sanitizer。测试只用隔离身份/合成文件，不读取用户存储或发送现场消息。

实现与测试完成后提交docs/reviews/task-012e2-mac-request-encoding.md及handoff、精确CI和结果。接收Windows12E1提交并正常合流，再生成同提交的两端验收包；未完成合流/验收前不标实机问题修复。本轮不修改Windows容量代码或单方面新增网络格式。
