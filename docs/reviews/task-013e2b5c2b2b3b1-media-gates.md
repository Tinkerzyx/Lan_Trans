# B5C2B2B3B1 向量整合与图片发送门控

## B5C2B2B3B1 已审向量整合与图片发送门控（2026-12-01）

H1/PR92完整a0ea13025174ef2e7b90128be3b7b3a4e6f4bc58已获Windows正式接收，精确CI46653490300双端全steps success。Windows W1/PR93完整874ed18703b43d7636d33a4ec34e3f42ddb3b948（base4c7a3de460220abb888f839d19055110133ccef8）六文件经Mac静态/独立验证及精确CI46654542231双端全steps success，已在Issue85/PR93正式接收合成范围，W1不再STATIC_ONLY。

Mac实际审阅：fetch pull/93/head到独立remote ref，不覆盖工作区；git diff --check原base..SHA退出0。按精确SHA导出四个Python/fixture/TEST keys文件至隔离临时目录，build/crypto-python/bin/python运行verify_file_capabilities.py退出0（/tmp/lantrans-w1-mac-verification.log）；独立核fixture SHA256 7d60ca68c86f9ab7cbf0266a41fdeb854ef74e70d732c2c6925226b015b9bd36。核公钥格式/EC65920006与EF00500004、RSA/CTR签名和四legacy0x60/62/base64/hex的RSA/CBC/PKCS7/SHA256/body。未在Mac运行Windows编码器，不冒称实机/生产配置或会Send的公钥handler已验证。后续不能要求EC含CTR或flags31，须分离真实声明与实际请求路径。

在H1上cherry-pick已审Windows六文件，依赖提交62fff88001d83459ab111b8528801268f04285cc；逐文件Git blob与原874ed187...完全相同，未混入旧Windows工作区修改，也未合并/关闭任何PR。原H1与W1固定/新生成向量将在本新head同一CI基线验证。

本B3B首增量落实Windows要求的图片发送独立门控：SessionClient supportsImageSend独立于普通文件，默认true保持既有legacy，原核transport明确false；ChatModel.canOfferImage与直接sendImage入口都检查该能力；图片按钮用独立条件，普通文件可用时页脚不宣称50MiB图片功能。普通文件offer/保存不改。原核集成在真实已Enable测试context+合成kind13普通文件ready后，断言canOfferFile=true但canOfferImage=false，直接调用sendImage不占fileSubmitting/不建preview，随后正常文件Offer/Cancel及8组合/Save/Reject/重连均保持。

只控制图片发送入口，不把旧图片回归或这个gate当新原核图片迁移/完整图片接收意图/目录已完成。正式kind13仍未自动发布，真实listener/Enable/revision/context失效撤销/端口冲突保文字及恢复仍待B3B2，当前附件按钮继续关闭。

验证：整合后`build/crypto-python/bin/python tests/protocol/verify_file_capabilities.py tests/protocol/file-capability-reference.txt`退出0；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b3b1-integration.log，含全核心/新门控/H1独立矩阵及在线文件/源绑定/聊天）；同前缀`bash tools/check-macos-images.sh`退出0（/tmp/b3b1-images.log，当前工作区legacy模型/图片字节/预览，未提交fixture不冒称云端覆盖）；`bash tools/build-macos-app.sh production`退出0（/tmp/b3b1-default.log），其余最终结果见追加。没有在Mac重跑Windows生成器，新head完整CI须另核。

用户三项tests/files已有改动保持/不stage；原92源/Windows生产源码/版本0.3.4不变，无生产Store/用户客户端/当前LAN/用户文件操作。H1本轮已收口hex，但历史准备态/last-card偶发与B4F现场补证仍保留；目录/图片迁移、12E2/13F未完成。

下一Windows审本新head媒体门控与六文件已审依赖的集成、精确CI，在本Issue及对应PR双处回执；无需启动生产客户端或用户配合。接收后owner=Mac做B3B2真就绪与撤销，不再要求Windows重新从零生成已完成W1。不合并关闭发行。

最终 `bash tools/check-original-core-window.sh` 退出0（/tmp/b3b1-window.log，含有界runner测试、实际SwiftUI/PNG渲染）；`python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b3b1-package.log）；`git diff --check`通过。新head CI待结果，不借W1/H1父提交成功替代组合head验证，未实际启用生产附件。
