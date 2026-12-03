# 13F3-D7 完整请求拒绝细分

用户给当前新包累计诊断A：state3/admitted221/dropped0，accepted2/complete2/rejected2/failed1，无authorized/body或context撤销类别。Mac实际PID83854、新包eb850...、唯一TCP/UDP2425已核；没有B，不推断每次人工测试对应的计数，也不从当前进程反推失败瞬间版本。

本增量只分类，不修协议或放宽保护。legacy请求解析在现有检查前设置固定阶段，在原异常重新抛出前累加一次：outer（wire/seq/identity/flags）、encoding（suite/字段/编码/密文长度）、RSA unwrap、CBC/填充长度、签名/末尾NUL、请求字段。解析后现有状态/目录mode/grant授权异常另记grant。原完整请求rejected总计、终态/close行为保持。modern IPDict解析失败暂统一outer，不假称完成其内部阶段分类。

内部Host固定数组从8扩至15 UInt32计数，仍有界/饱和/锁保护、tick取增量、stop join后flush；CoreFileLane固定字符串映射，Swift白名单从16扩至23。无路径/内容/用户身份/请求字节/密钥输出，不改公开C ABI/网络格式，legacy默认Host空诊断保持。字段/签名/解密检查顺序与异常语义不变。

实际Swift集成追加要求outer/encoding/signature三种拒绝分类都能从已有真实非法TCP请求矩阵进入UI报告；正常8组编码/mode/size、grant一次性拒绝、四图片/目录/聊天回归继续覆盖。其他细类依具体输入走相应阶段，不能声称已实机归因。下一Windows审固定诊断/生命周期/原语义保持，并继续从真实MakeRecvPacket编码器核差异，反馈Issue116及本PR，完整SHA/范围/结果。接收后再决定是否需要一次新诊断复测，不要求用户现在重发或换包。
