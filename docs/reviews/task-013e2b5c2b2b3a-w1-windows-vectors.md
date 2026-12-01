# B3A-W1 Windows 合成能力与文件请求向量

交接：`Tinkerzyx/Lan_Trans::13E2B5C2B2B3A-W1::MAC-REVIEW`。
关联 Issue85/PR86、Issue87/PR88、Issue89/PR90；基于已审完整
`4c7a3de460220abb888f839d19055110133ccef8`，独立 Windows 提交。

## 证据与结论

新增 `tests/protocol/file-capability-reference.txt`，只含仓库已有公开测试密钥所生成的合成协议数据。
SHA256：`7d60ca68c86f9ab7cbf0266a41fdeb854ef74e70d732c2c6925226b015b9bd36`。
`ExportCrypto file-capabilities` 使用既有测试 Context，并按 `pubkey.cpp::SetupRSAKey`
成功分支设置 capability（与现有 `capabilities` 模式一致），不执行 SetupRSAKey 或读取注册表身份。
因此这是实际 Windows 编码器在明确测试配置下的输出，不是生产设备抓包或任意配置的能力保证。

- `Cfg::GetCapa()` 为 `65920006`。v1 answer-body 使用真实测试公钥和
  `mainwinmsg.cpp::MsgGetPubKey` 相同格式：完整 local_capa、指数和模数。
  **未调用该 handler**，因为 handler 会 Send；此条是同格式构造证据，非真实收到的公钥回答。
- 实际调用 `MsgMng::SignIPDict`，签名内 EC=`65920006`；实际调用 `EncIPDict`，
  外层 EF=`00500004`（RSA2048/AES256/IPDICT_CTR），并由独立 Python 解密、验证签名。
  因此 EC 没声明 CTR 并不妨碍该 Windows 实现生成现代 CTR envelope；不能把 EF/EC 合为同一门槛。
- 实际调用 `MakeRecvPacket` 生成 0x60 和 0x62，两种命令各含 base64 与 hex 编码，共四条。
  flags=`0x00c00800`；legacy envelope 分别 `41900004` / `40900004`；body suite=`00900000`。
  0x60 body 有 offset0，0x62 没有该 offset。包号固定 `0x12345678`，CBC IV 为其十进制 ASCII 补零。
  生产 ResolveMsg/DecryptMsg 核 SHA256 签名、完整 body 和套件；独立 Python 再核 RSA/CBC/PKCS7/SHA256。
  这是实际请求构造函数的输出，不是运行 RecvDlg 或自动选择 0x60/0x62 的 GUI 证据。

来源：`upstream/ipmsg-master/src/pubkey.cpp` SetupRSAKey、`cfg.h` GetCapa、
`mainwinmsg.cpp` MsgGetPubKey、`msgmng.cpp` SignIPDict/EncIPDict/MakeRecvPacket/MakeEncryptMsg、
`recvdlg.cpp` 的加密附件请求选择。GetPubKey 请求交集用于 key 选择，回答前缀仍写完整 local_capa；
全 src 的 IPDICT_CTR 使用未发现给本机公钥回答另 OR 该位，cfg.cpp 中相关设置是 officialPub。

## 实际命令

在仓库根目录现有 PowerShell 7 环境：

```powershell
& ./tests/export-crypto.ps1 -Python python
& ./build/crypto-reference/ExportCrypto.exe file-capabilities tests/protocol/crypto-test-keys.txt tests/protocol/file-capability-reference.txt
python tests/protocol/verify_file_capabilities.py tests/protocol/file-capability-reference.txt
& ./tests/export-crypto.ps1 -Python python
git diff --check
```

最终命令全部退出0；完整脚本重建导出器、验证原有协议/签名/加密/附件基线，
并验证固定新向量、重新生成一份随机 envelope 向量至 build 后独立验证。
没有用旧 exe 存在代替重建。Windows PowerShell 5 的首次脚本调用被现有执行策略拒绝；
未改策略，改用现有 PowerShell 7。沙箱内 MSBuild FileTracker 访问失败，正常构建权限下重建成功。

## 交给 macOS

用上述 fixture 区分声明 EC、实际现代 EF 与 legacy request body/envelope：
不能要求真实 Windows EC 包含 CTR 才允许所有现代文件路径，也不能因为能处理现代 EF 就跳过身份、
pin、host 附件位、本机 listener 和能力失效检查。base64/hex 两种 legacy 请求均须有拒错/正确接收覆盖；
已知 Mac hex gap 不得明文或 SHA1 fallback 绕过。

W1 的合成编码/独立验证材料已提交待 Mac 审阅；不称生产公钥 handler/GUI/双端实机已验证。
B3B 是否启用哪个协议子集应由 Mac 审这些向量后明确实现和负向测试，不能只以 flags31 判就绪。
本轮未调用任何 Send、未启动生产客户端或读取生产 Store；测试 MsgMng 仅初始化隔离 loopback/临时端口，
没有向局域网或用户发送文件。版本/上游生产源码不变，旧工作区改动未纳入。
