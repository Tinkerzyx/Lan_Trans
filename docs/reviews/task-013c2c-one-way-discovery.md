# LanTrans 13C2C 单向发现现场记录

状态：发现步骤未通过，已停止；未进入文字或附件发送。2026-11-30。受测源码851d8d98e5d4c2649497800d0f515796bd27570b；Windows固定材料据准备回执ed54b165bc3a512aec5c6d97cd457aa36cb1f896，Mac固定材料据13C2B回执。未再次获取Windows进程/包证据，不把准备核验视为现场重验。

## 用户观察与本机检查

用户在双方正常启动后执行发现步骤，报告Mac原IP Messenger能看到Windows用户，Windows LanTrans联系人看不到Mac。用户没有报告发送测试文字/文件，按操作卡停在发现；其余现场项目未执行，不填成功。

Mac端pgrep/lsof只读复核：同一个IPMessenger进程仍独占UDP/TCP2425，无LanTrans匹配。没有发探针、抓包、读取消息内容或调整网络/防火墙/权限，也未强退/重启。

## 确定的源码限制

固定源app/Program.cs:49的Contact.IsDeviceId仅接受device-加64位小写hex。ApplyState在:241对hosts中非此格式ID执行continue，:247对messages的非此格式peer也执行continue；正式本地deviceId非空时这些条件生效。

core/EngineService.cpp:71附近Peer对非LT3用户名有Encode(username+换行+hostname)兼容fallback，不会生成device-格式；原版Mac MessageCenter::startupServer使用用户名/原指纹身份。因此原版身份即使被底层列入hosts，也会被现Windows正式界面过滤，收到的消息同样可能不可见。该限制在固定受测Git树中已核对，不只是未提交工作副本差异。

这是一处足以阻断原版候选GUI兼容的确定条件，与本次现场现象相符；没有Windows实时快照/包证据，不将其写成已证明本次发现包到达或唯一网络原因。13C1只核对原生fallback，漏看WPF界面过滤，现已修正矩阵，不再暗示原版可直接在Windows联系人中出现。

## 下一步

交Windows端13C2C-F1静态核对原生fallback至WPF联系人/消息展示路径和最小适配建议；不改变代码、放宽Contact.IsDeviceId、伪造身份或关闭保护。当前不要求用户手填IP、重复刷新/重启或发送。确认后Mac端汇总13C3：原版只适合作为有适配的复用候选，身份/信任与展示必须纳入13D组合决策，再另派适配/复测。

F1已由Windows审阅接收9d828e8ce9d8caeaa31389a34c36b7f8f14e3720，无阻塞文档项。确认完整fallback/Snapshot/Runtime/NativeEngine/ApplyState链路，未取得本次网络到达证据。13C3综合已完成，进入13D组合决策；停止原版现场重试。
