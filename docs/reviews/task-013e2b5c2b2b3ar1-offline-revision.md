# B5C2B2B3AR1 自然离线修订号回修

## B5C2B2B3AR1 自然离线能力修订号P2（2026-12-01）

Windows在Issue85/PR86审完整2db7b3fac358ae89639d8b525d2478ce4818a3d8暂不接收：LT_DTick自然45秒离线只清online、未推进cap_revision，不能给下一就绪/撤销层提供一致失效版本。本轮先修P2，不进入B3B。旧CI46637392579交接时仍运行，不称父提交已验收。

CorePeerDirectory::tick在生产Discovery在线状态确实变化的原分支，按该contact的peer调用现有updateCapabilities(peer,nil)，推进revision并沿用不可回绕处理；保留crypto/ticket/host选项。只有状态变化推进，读取和同状态重复tick不任意加版本；EXIT的已有分支保持。

PresenceTests沿用既有TimedDirectory测试时钟和真实生产routePacket/Directory/Discovery状态：测试providers/独立临时Store、真实ENTRY及有效41d00004公钥回答/确认pin形成flags31观察；无EXIT/新报文，last_seen=1，time45000仍在线且revision不变，time45001自然离线，online清零/revision增加而ticket/crypto/options保持；重复读取及time45002 tick版本稳定，time45003 ENTRY恢复全观察且revision再次增加。无需等待45秒或实体LAN，不增加生产身份/时钟覆盖。

### B3A-W1状态与后续策略修正

Windows反馈为STATIC_ONLY：尚未运行导出工具或新增向量/提交，不能称W1完成。静态核GetCapa和v1公钥回答/签名EC保留65920006，未见本机cap额外OR现代CTR；现代envelope EF固定含CTR与声明EC是不同字段。Windows普通文件实际路径多为legacy0x62，0x60用于对应模式，body套件AES256|PACKETNO_IV，envelope41900004/base64或40900004/hex。故B3A的现代flag8仅表示声明中该位存在，缺它不能反推Windows不支持现代格式，也不能把全部flags31作为最终双端就绪政策。下一B3B必须依据真实路径/向量确定，不要求错误套件使真实Windows永久不就绪、不以synthetic41d00004冒充Windows声明、不回退无认证明文/SHA1；hex缺口仍须真实修复。

Windows下一步复审新完整SHA/精确CI及自然超时回归，在本Issue/对应PR双处回执。W1另请用已有合成keys/导出路径补实际回答EC及0x60/0x62两种编码fixture，反馈可核命令/源码位置/独立PR，仍不启动生产客户端/读Store/发LAN或用户文件，无需用户配合。接收及字段证据明确后owner=Mac做B3B真实Enable/listener/修订号门控与撤销、失败保文字/恢复、图片独立禁用，再hex/目录图片/12E2/13F。

原92源/Windows/版本0.3.4不变，用户三项tests/files改动不纳入；既有legacy hex/准备态last-card/early EOF和B4F补证边界保持。仅test身份/隔离Store/loopback或内存路由；正式不Enable、不广播能力、不发kind13或开按钮，不合并关闭发行。实际最终命令结果见追加。

最终命令结果：`bash tools/check-ipmsg-core.sh` 退出0（/tmp/b5c2b2b3ar1-core.log）；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b3ar1-integration.log，含全核心/新增确定性超时及原在线文件/源绑定/独立聊天）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b3ar1-default.log、package.log）；`git diff --check`通过。只修离线状态分支/测试，未重跑已知hex失败的完整legacy文件工作区，未声称其通过；未新增Windows向量。
