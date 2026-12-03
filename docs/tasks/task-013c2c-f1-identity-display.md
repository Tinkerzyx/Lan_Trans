# LanTrans 13C2C F1 Windows身份展示路径核对

交接标识：Tinkerzyx/Lan_Trans::13C2C-F1::WINDOWS-REVIEW。对象Windows审阅端，状态待静态核对。当前互相发现步骤失败，不发送文字/附件；不是要求Windows直接放宽正式产品。

用户现场：Mac可见Windows，Windows联系人不见Mac。Mac只读确认仍独占2425；完整记录见[单向发现](../reviews/task-013c2c-one-way-discovery.md)。

核对固定源851d8d98e5d4c2649497800d0f515796bd27570b：core/EngineService.cpp::Peer与Snapshot的非LT3 fallback，app/Program.cs::Contact.IsDeviceId和ApplyState的hosts/messages过滤。请确认底层可有兼容ID而正式WPF主动隐藏这一链路，并指出是否还有直接相关的显示门槛。无需读取实时联系人快照、用户标识/历史/密钥，不构建/启动/探测/抓包/发送。

只提出最小适配边界：优先保留LanTrans稳定身份/信任合同，在未来Mac原生模块适配时接入既有身份；如果考虑旧IPMsg兼容界面，需单独说明普通联系人与已认证设备的区分以及消息/附件/打印约束，不能简单删除过滤或把非认证联系人当LT3。当前不实现任何方案，正式决策留13D。

审阅指令完整head SHA、Issue和PR链接在两处交接正文列明；固定受测源另列，不混淆。反馈同时放本Issue及PR：标识、完整审阅SHA、源码链路结论/需改项、现场证据限制、实际是否运行/发送、最小适配建议、下一方及唯一下一步。

接收后Mac端执行13C3综合差异，将发现失败和确定身份显示限制纳入复用矩阵，然后两端13D决定组合；不要求用户先把不兼容原版测试成成功，不提前关闭13C整体或宣称网络已定位。
