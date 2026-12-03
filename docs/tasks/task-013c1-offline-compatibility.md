# LanTrans 13C1 离线兼容对照

状态：Windows已静态接收851d8d98e5d4c2649497800d0f515796bd27570b，无阻塞项；下一阶段13C2A操作卡审阅。前置13B已由Windows接收c98e78b，PR#5未合并；本分支以13B为基础，保持独立增量。

范围：先核对原Mac IPMessenger与LanTrans Windows/Mac现有合同，调用原始代码解析既有Windows合成参考；不启动应用、发送数据或改变产品网络路径。不覆盖13C2实体互通及13C3最终对比。

交付：tests/upstream-macos/中的离线入口与夹具准备、tools/check-ipmessenger-offline.sh，以及13C1回执。数据复用tests/protocol现有公开合成样本，生成JSON只放build/task13c。脚本先刷新13B原始对象文件，排除main.o并用测试main链接原对象，不运行NSApplication，不调用startupServer、消息收发、文件打开/保存或密钥管理。

通过条件：原始Hex/Base64编码与解码和Windows参考字节相同；六组legacy附件由原MessageCenter解析，名字/ID/64位大小/类型/数量匹配。IPDict样本在本轮只作为二进制向量，不宣称上游会解析IPDict；未测完整消息密码学或文件流。

Windows接手只静态核对矩阵与原有Windows分支选择，确认不同身份、无CAPFILEENC时的行为和图片位要求。不要求构建、运行或发送文件。接收后先安排13C2的具体参与者/同端口/构建/合成数据；现有保护合同不允许的路径只记录不兼容，不通过降级设置追求成功。
