# B4F 实机执行记录

## B4F 实机现场回报与Mac收尾（2026-11-30，America/Los_Angeles）

用户提供Windows192.168.1.7并确认可配合，Mac192.168.1.2。启动前重核固定候选exe SHA256=6ebaa802ce90839dfdd42e0bebd7588ebc174207939a1ea717619257d97cda29，runtime完整4cd1ac4480da3808a0e26a7877b0f46b37335dd0；lsof当时已无旧实例占用，无需退出/强退。打开固定build/task13b4f/同SHA/LanTrans.app，原生窗口标题LanTrans Ver.0.3.4，输入192.168.1.7→Connect后看到Max-Laptop确认弹窗，完整fingerprint53953f6fd5ecfbc55733f0009abbbea6a59bb731e91df3045176df26443170d1。未由Mac agent点击接受；等待Windows/用户核对，不运行旧启动脚本。Mac进程PID93046为唯一UDP2425拥有者，无候选TCP附件监听。

随后用户明确回报“互相认出，并且互相信息文字发送都通过”。Mac agent再次读取实际原生窗口：已连接/Max-Laptop已确认聊天身份/在线192.168.1.7，消息区存在本机送达标记及入站文字。用户回报作为现场证据，与Mac可直接观察事实分开；不复制消息正文进文档。此轮未证明UTF8换行/16384长度/无重复计数/Windows送达标记，也未独立得到Windows实际路径/hash/PID及整指纹对比回执，不从成功文本推断这些细节。

按既定执行卡完成Mac收尾：点断开→实际界面已断开；lsof无2425拥有者；只重连一次→仍出现相同完整指纹的新明确确认弹窗→选择拒绝→界面“已拒绝公钥，未建立聊天”，发送按钮禁用，未再发送。Cmd-Q正常退出，CUA返回App quit；lsof确认UDP/TCP2425无owner且/bin/ps无PID93046。未关闭Windows进程，Windows EXIT/离线观察仍待Windows回执。

已向Issue56/PR57双处发STAGE1-DISCOVERY、STAGE1-OFFER、TEXT-PASS-AND-CLEANUP交接，Windows后续需以repo专属ID补本侧材料及现场观察；不得仅复制Mac回报冒称独立执行。当前结论：基础双向发现/文字用户回报通过，Mac连接/送达入站/重连拒绝/退出端口释放直接观察通过；Windows独立补证待收，未标整体验收或关闭任务。候选默认未替换，附件/hex/目录图片、12E2替换回归及13F仍待。用户三项tests/files修改未动。
