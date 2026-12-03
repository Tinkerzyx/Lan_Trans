# B5H1 legacy hex文件请求

## B5H1 既有legacy hex请求兼容收口（2026-12-01）

已核PR90/Issue89正式接收4c7a3de460220abb888f839d19055110133ccef8：能力观察/自然离线P2/有界窗口诊断在该head收口，精确CI46647713145双端全steps成功。B3B仍依赖Windows W1真实向量（当前STATIC_ONLY），为继续推进，提前处理计划内独立hex缺口，编号13E2B5H1；不替代W1/B3B验收，不开启正式附件。

MacFiles::parseLegacyRequest原只接受41900004/base64，现接受既有Windows40900004/hex。复用已有number(hex)严格解析每个字节对，输入非空/偶数/至多2048字符；分派仅按精确419或409值，后续wrapped/signature256字节、CBC ciphertext非空/16字节对齐/<=1024、同UID/端点/pin、RSA2048 unwrap、AES256-CBC packet IV、SHA256/NUL、授权grant和连续CTR文件体全保持。没有增加协议/算法或NOENC/SHA1/plaintext回退，现代IPDict路径不变；同时覆盖大写hex0x60与小写hex0x62。

新增受版本控制的独立Python OriginalCoreLegacyFileOracle，复用既有测试oracle的pack/parse/cryptography primitives，不用产品crypto/codec或未提交tests/files。真实live adapter源选择/公开Offer发原核FILE，对端构造legacy CBC请求，认证后读连续CTR（0x62含加密header、0x60直接body）。base64/hex ×0x60/0x62 ×0/900字节JSON命名fixture共8组逐字节一致，native state4/completed正确，消耗后重放无字节。hex0x62/900另测odd/非hex/错误RSA长度/超大cipher/不支持suite/编码标签混淆/签名/身份8类拒绝无源码字节，随后正确请求仍成功。此独立Python证据不等于W1真实Windows导出fixture。

验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5hex-integration.log，内含全核心、8组真实原核legacy矩阵、负向及已有在线保存/拒绝/取消/重连/源绑定/独立聊天）。`bash tools/build-macos-app.sh test` 退出0（/tmp/b5hex-legacy-build.log）。基于当前工作区用户三项既有fixture改动，`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-files.sh` 和同前缀`bash tools/check-macos-images.sh` 均退出0（/tmp/b5hex-files.log、images.log），20交替/双向0/17/65537/64MiB、0x60/62/base64/hex、授权拒绝/目标不覆盖/取消超时重连及PNG/JPEG/GIF/BMP字节/预览检查通过。此前明确的hex early EOF本轮不再复现；历史last-card/初始准备态偶发问题未作为已修复，不因本轮通过宣称长期稳定。

`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5hex-default.log、package.log）；git diff --check通过。工作区三文件tests/files/FileIntegration.swift、FilePeerTests.py、ImagePeerTests.py完整保留，不stage/不改写/不纳入PR；本地工作区测试结果与新增可在干净CI复现的独立矩阵分开报告。没有把未提交fixture称作本PR的云端覆盖。

只改复用MacFiles公共解析分派及原核独立测试，原92源/Windows/版本0.3.4不变；无用户客户端/生产Store/当前LAN/用户文件操作。旧图片回归通过不等于新原核Swift图片入口已启用或目录/Windows实机已验收，正式附件按钮仍关闭；B4F现场补证保持。

下一Windows审H1精确suite/编码边界、复用认证/授权不降级、独立矩阵与工作区测试证据边界、精确SHA双端CI，在本Issue/对应PR双处回执。仅静态/合成，不需启动生产客户端或用户配合。W1实际能力/回答EC/legacy请求向量仍独立待Windows提交关联Issue85，不以本Pythonoracle冒充完成；字段证据明确且接收后Mac继续B3B真listener/Enable/revision门控撤销与恢复/图片隔离，再目录图片/12E2/13F。不合并关闭发行。
