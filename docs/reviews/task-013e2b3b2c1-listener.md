# 13E2B3B2C1 独占UDP监听事务

## 13E2B3B2C1 独占UDP监听事务（2026-11-30）

B3B2B精确CI46480131290已核实Windows/macOS双job success；PR39尚无正式review，不能称已验收。继续独立增量C1，将原测试桥内socket/bind抽为正式库内部CoreListener类别，保留原MessageCenter单udpSocket、原worker/pump及Stop屏障。先完成所有选项/非阻塞/CLOEXEC/bind/getsockname再发布fd；关闭reuse，端口冲突BUSY、不静默换端口，失败关闭局部fd且不关闭已准备的Store/runtime。pump/worker注册失败沿既有close终止句柄；Stop后的句柄不可重新启动。生产内部方法支持指定网络字节地址及主机字节端口，公开LT_ICStart仍关，不提供运行时身份或生产绑定覆盖。

测试构建loopback入口复用该正式库方法，新增端口占用失败后同句柄成功启动、重复启动BUSY/输出清零、第二socket不能占据活动端点，继续原发现/密钥/密文/回执/16KiB及Stop重绑定。补测选项和已停止runtime拒绝绑定。无生产Prepare、实际客户端或LAN广播；原92源/Windows/版本与三个既有tests/files修改保持。

下一C2：串行生产Start事务整合既有Prepare、明确运行状态/错误，启动回滚；C3：有界周期ENTRY/EXIT与presence/接收节流，最后B4原LanTrans UI。C1只是B3B2C子项，整体生产生命周期与真实Windows互通仍待完成。

实际验证：`bash tools/check-ipmsg-core.sh`退出0（`build/ipmsg-core/check-listener.log`）；新增监听检查和原真实UDP回环全部通过，旧ABI/providers/runtime/timers/crypto/chat/目录基线保持。`git diff --check`通过。旧Chat/codec未变，本轮未重复旧独立Python测试；Windows由新精确CI验证。
