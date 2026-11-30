# B4B 发送关联与联系人呈现

## 13E2B4B 发送关联与presence呈现（2026-11-30）

以B4A完整9908c7a7df856afec5371518dbe7afe0765c22a7为base继续，B4A Issue46未见Windows正式回执，不称已验收或合并。新增LT_ICSendTextTracked输出既有Chat包号，失败先清零；旧SendTextTo及wire格式保持。lane/目录串行复用同一Send，非另建队列/身份/Store。可选coreChatStatus回调带code/peer/packet，Facade用原V2诊断code、十进制包号text与完整peer span承载DELIVERED/FAILED；老测试host无新方法仍走旧报告。没有新增V2结构或网络字段。

候选Swift adapter启用supportsTextSend；明确确认后调用tracked，主线程先completion(request=packet)再发kind5“待发”卡片，draft按原模型成功队列回调清除；入队不是送达。drain仅接所选完整peer的chat_delivered/chat_timeout且能解析UInt32包号，映射原kind7/8，由现有模型更新同generation+packet卡片；失败保留草稿，超时沿旧模型恢复草稿。断开/重连代次过滤保持。接收仍仅发布认证正文。文件不声明支持。

每100ms最多512项presence快照，变化时一次事件到主队列，现有侧栏加“已发现设备（未认证）”名称与在线/离开/离线显示；只读呈现，不点击自动换对端、不自动信任。列表与Chat ready分离，断开清列表。默认旧产品构建保持，只有原核候选启用新实现。

验证：bash tools/check-ipmsg-core.sh退出0（/tmp/b4b-core.log），新增tracked返回packet与原socket实际加密/回执匹配和V2 peer长度断言，全部旧基线/C2/C3保持。首次把候选构建与核心检查同时启动导致同archive写入冲突，已改为串行重跑通过，不是代码失败。旧Swift ModelTests单独编译运行退出0，草稿/容量/旧代次隔离保持；候选构建和UIAdapterSmoke验证tracked能力/非法IP在Prepare前拒绝/未连接或旧generation发送返回5、request0，无生产身份或网络启动。完整旧应用文件early EOF问题沿B4A仍未定位，本轮未重跑整套，不把该失败写成通过。用户原三个tests/files修改保留，未纳入。

当前B4B仍为候选接入，不是产品换核或实体GUI互通证明。下一Mac B4C：候选Swift adapter到真实回环对端的端到端发送/回执/超时/重连测试、联系人与明确确认交互验证，定位旧文件检查失败，再决定默认构建切换。Windows审代码及同SHA CI，Issue/PR双处反馈；不启动客户端、不发文件，用户无需操作。附件授权/文件目录图片、12E2替换回归及13F仍待。
