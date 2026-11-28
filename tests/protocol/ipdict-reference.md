# Windows IPDict 序列化参考样本

`ipdict-reference.txt` 是在 Windows 上直接调用现有引擎使用的 `upstream/ipmsg-master/src/TLib/ipdict.cpp` 的 `IPDict::put_* / pack / unpack` 生成的固定字节。输入是测试人工构造的数据，不是抓包或完整生产消息，不包含身份、签名、加密密钥或真实用户数据。每个样本已通过上游反序列化、再次序列化的逐字节回环。

格式是 ASCII 的 `name hex`，每行一个完整 IPDict 帧；注释行以 `#` 开头。输入语义和插入顺序以 `ExportIPDict.cpp` 为准：

| 名称 | 构造内容 |
| --- | --- |
| empty | 空字典 |
| integers | ZERO=0、NEG=-2000、MAX=有符号 64 位最大值 |
| utf8-empty | 中文/表情/冒号/换行 BODY，空字符串 EMPTY |
| binary-nul | DATA 包含 NUL、冒号、0xff、Z、NUL、0x80 |
| insertion-order | 先 Z=first，再 A=second，不能按键排序 |
| replace-key | 更新上例已有 Z 为 updated，核对键位置 |
| nested | 同一子字典分别作为裸字典 DICT 和完整 IPDict IPDICT |
| integer-list | VALUES=[-1,0,2048] |

Windows 重现方式（Visual Studio 2022、现有构建工具）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1 -CoreOnly
powershell -NoProfile -ExecutionPolicy Bypass -File tests/export-ipdict.ps1
```

默认只生成临时文件并核对 Git 中的固定样本；若有意更新，审查生成器和上游行为后显式使用 `-UpdateFixtures`。不修改上游序列化器来迎合参考文件。

重要长度约定：上游 `pack_size()` 为末尾 NUL 预留空间；`pack()` 返回实际帧长度，不含该终止字节。本文件只记录返回长度内的字节，值中的 NUL 仍全部保留。

本轮不验证完整线上 IPDict 消息字段、签名覆盖范围、密钥封装或附件目录流。它只为下一步共享基础编解码提供可复现参照。
