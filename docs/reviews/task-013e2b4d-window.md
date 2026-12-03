# B4D 窗口与实机准备

## 13E2B4D 窗口离线验证与实机准备（2026-11-30）

在B4C完整3d023604dc08e9192e80eddaf4a8cfa9ff9164ec上继续，Issue50暂无Windows回执，CI46493060259最近Windows运行/Mac排队，不能称已验收。默认构建仍不换核。

候选侧栏现在同时显示发现名称、在线/离开/离线与IPv4；当前聊天卡片明确“已确认聊天身份”，不把发现在线当成认证。确认弹窗名称取同peer的presence显示名（没有则回退），仍绑定原票据/完整指纹；手工输入IPv4选择流程保持，发现列表只读，不自动换对端/自动信任。附件不可用提示改为本机功能正在接入，不误称对端能力不足。旧产品默认提示保持。

新增编译隔离LANTRANS_WINDOW_RENDER仅用于fixture渲染二进制，排除真正App入口，使用WindowFixture注入事件、从未实例化SessionTransport/调用生产Prepare或Start。链接production归档仅满足类型/默认参数，不能误写“未链接网络”。模型断言检查联系人状态、明确确认/消息送达及附件禁用；NSHostingView实际离屏渲染现ChatWindow为build/ipmsg-core/window.png（1040x720逻辑点），使用候选包官方icns，人工读取图像检查三状态/地址/消息卡片/草稿区/附件提示。此为真实SwiftUI布局离屏快照，不是运行中的用户窗口或原生弹窗点击测试；没有假称实机验收。新check-original-core-window.sh进入CI。

实机步骤见docs/tasks/task-013e2b4d-device-preparation.md：Windows本轮审查准备计划、回报版本/hash/指纹显示入口与端口冲突，不运行或发送。Mac下一须先核依赖/精确CI，再派独立编号执行任务，固定完整SHA和candidate二进制hash。未来按发现→整指纹核对→少量双向文字→一次断开重连/拒绝→退出端口释放顺序，有失败停在该步；不测附件，不用重启替代诊断。反馈本Issue/PR双处，不混其他repo任务。

下一B4E：依赖审阅/CI收口后，实际候选窗口交互及有界Windows双机执行；本轮只完成离线窗口/模型检查及计划，不启动生产应用/广播LAN/读生产Store。B4整体/默认替换仍未完成。文件hex缺口沿B4C诊断保留（工作区新增hex拒绝，已提交base64基线通过），用户三个tests/files改动未纳入。附件文件目录图片、12E2替换回归/13F仍待。

实际验证：`bash tools/check-original-core-ui.sh`退出0（/tmp/b4d-build-final.log）；`bash tools/check-original-core-window.sh`退出0（/tmp/b4d-window-final.log），已用图像查看工具人工检查最终PNG；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b4d-integration.log），新地址/显示名映射保持原端到端收发/重连/超时。`git diff --check`通过。未改网络C内核，本轮未重复全核心/旧文件基线；文件hex缺口保持公开，用户既有改动未纳入。
