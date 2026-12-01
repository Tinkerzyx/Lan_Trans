# B5B1 原TCP与附件密钥上下文

## B5B1 原TCP监听与附件密钥上下文（2026-11-30）

以B5A9dcfcaba9da02fdafe40bcd24bd7295aade8cfe6为base，Issue61未见review；随后独立核PR62精确双端CI成功，不当正式接收。当前实现B5B第一增量，完整Facade/目录附件路由仍待B5B2。

CoreListener类别新增TCP事务：局部fd/非阻塞/CLOEXEC/SO_NOSIGPIPE，原MessageCenter.tcpSocket单owner，不开reuse、无fallback端口，bind/listen/getsockname成功才发布；冲突BUSY/输出0且可重试，重复绑定BUSY，原shutdownServer runtime屏障后关fd。fd限FD_SETSIZE以匹配文件引擎select。

同MacFiles新增借用listener构造参数，验证非阻塞stream且fd范围，不新开监听；文件Engine/runner只accept及拥有连接fd，不close借来listener。legacy构造默认仍自持监听，ownedlistener在nonblock失败时关闭以免构造异常泄漏。所有转select的文件连接nonblock前检查FD_SETSIZE，失败沿既有关闭路径。明确要求借listener独占给此Engine且活过Engine，不允许原TCP worker和文件runner同时accept。

CoreFileContext内部C接口新增provider file key租约：规范LT3/publicDER，拒未知/self/变钥，必须已由明确确认路径pin；单provider仅一附件上下文，第二次BUSY/输出null。不自动pin、不导出私钥、不建第二Store。peer key由上下文拥有，ownKey仅借同Store指针；调用者必须先cancel/join Engine，再free context，最后provider。创建/free需沿provider外部串行契约；尚未接Facade，因此不改变实际Prepare/Start/Stop行为或公开客户端API。getter只给内部crypto handle，不给私钥字节。

FileListenerTests实际test provider同Store/key检查、未知peer拒绝→fixture显式确认→file context、相同own公钥/peerDER、第二context拒绝和释放后可重取；原TCP临时loopback占用失败/同对象重试/重复绑定/选项，实际既有文件runner借原fd且无授权offer时拒连接不发数据，cancel/析构join后借fd仍有效，free密钥后原shutdown关闭fd/新连接拒绝。没有将TCP TIME_WAIT误当立即可重新bind；以fd失效/不再接受连接验证释放。首次SO_ACCEPTCONN校验在本机getsockopt失败导致测试异常，已改用可用SO_TYPE/非阻塞/fd校验并由原bind/listen事务保证监听，失败已解决。

初次完整core失败已解决；最终全core检查见追加验证。legacy test app构建通过（/tmp/b5b-legacy.log）。未修改的干净FileIntegration对新legacy归档运行出现line29 precondition失败，next inbound card已入数组导致last.completed不等本次outgoing size；与新hex需求是不同测试竞态。临时/tmp/B5BFileIntegration.swift仅将该断言按outgoing文件名匹配，独立Python完整既有文件基线通过（/tmp/b5b-files-diagnostic.log，20交替/双向大文件/拒错误授权/取消/重连）。这只是诊断对照，不称未修改全基线成功，不覆盖/纳入用户三项tests/files改动；工作区hex缺口保留。下一测试修复需单独最小hunk与用户已有fixture兼容。

当前不启用附件能力/按钮：原MessageCenter TCP帮手、provider租约和借fd引擎已测试，但Facade尚未拥有context/host/runner，未接已确认目录的offer/命令到文件事件/UDP预算。B5B2需实际收包路由和Stop统一归属后，才能B5C授权取消/普通文件UI，再目录图片。没有实机发送/生产Store/2425测试，原92源/Windows/版本保持。Windows本轮审代码/所有权与结果边界、同SHA CI，Issue/PR双处回执；用户无需操作。

最终验证：`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b-core-verified.log），包含新增FileListenerTests及所有旧核心/文件Host/发现/Chat回环，原92源及生产测试符号隔离保持。旧legacy回归结果按上段失败/临时对照分开，未将其伪报为全绿。`git diff --check`通过。
