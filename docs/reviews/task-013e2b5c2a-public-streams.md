# B5C2A 公开收发与重绑审阅

## B5C2A 公开文件成功流与 TCP 立即重绑（2026-11-30）

上一步 B5C1 的完整提交 d3a77dfe415de2c53eee6f50bf4b3387849e7d39 已获 Windows 在 PR70 正式接收；精确 CI46595187895 双端 success。本增量仅补其指出的公开 API 成功路径/落盘/重绑证据，不称完整 B5C2。

DiscoveryPumpTests 的成功出站改用公开 LT_ICFileCommand Offer，native 分配 ID 与事件一致；原 Facade/UDP/原 TCP 实际送出并逐字节验证18字节。新增签名入站 offer，经公开 Save 指定测试临时目标前确认目标不存在；测试 peer 接收真实 TCP 请求、认证并解析参数，回传17字节密文，Mac 到 state5 后落盘内容逐字节一致。再发不同 packet 的合法 offer，Save 到既有目标必须 state7/error4，内容不变且无遗留 .part。高位 incoming ID 保持完整。

原 TCP 帮手加入 SO_REUSEADDR，处理完成连接后 TIME_WAIT 的重绑；未加 SO_REUSEPORT，UDP 不变。实际成功文件流后 Stop，再用同一原帮手立即 bind 原 TCP 端口；FileListenerTests 另测关闭借监听 runner 后立即重绑，并用第二 owner 同端点竞争必须 BUSY/输出0。并不改变 wire、加密或现有授权规则。

验证命令与结果：
- `bash tools/check-ipmsg-core.sh`：初轮退出0，最终补充“成功流后原帮手立即重绑”断言后的全套结果见本节追加。
- `bash tools/build-macos-app.sh production`：退出0，/tmp/b5c2a-default.log。
- `python3 tests/session/PackageTests.py "$PWD"`：退出0，/tmp/b5c2a-package.log。
- `git diff --check`：提交前检查。

仅 loopback、测试身份和临时文件。peer 用独立密钥但复用项目 crypto/codec，不是独立 Python 密码学 oracle；不是 Windows 实机文件互通。没有启动用户应用、读生产 Store 或向当前局域网发文件。原92源、Windows与 VERSION0.3.4 保持；用户已有三个 tests/files 改动不纳入。既有 legacy 准备态/last-card/hex 缺口仍保留，本轮未重跑完整 legacy 文件工作区，不称全通过。

下一 Windows：只审本增量公开成功流、保存防覆盖、SO_REUSEADDR/单 owner 及精确 SHA 的双端 CI；无需运行客户端/传文件。在本 Issue 与对应 PR 双处回执。接收后下一 owner=macOS，B5C2B：Swift 不可变 UI/native generation、peer、transfer 绑定的附件卡片/明确保存授权/取消，远端能力与本机 listener 就绪；hex、目录/图片、12E2 替换回归、13F 最终验收随后。当前附件按钮仍关闭、不广播文件能力。未合并、关闭或发行。

最终 `bash tools/check-ipmsg-core.sh` 退出0（/tmp/b5c2a-core-final.log），包含成功流后原帮手立即重绑与所有旧核心回归、原92源校验/生产测试符号隔离。`git diff --check` 退出0。正式构建与打包检查对应同一产品源码；最后只追加测试断言和交接文档。
