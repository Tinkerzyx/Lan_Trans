# LanTrans 13E2A 实现回执

2026-11-30，Mac实施完成，待Windows代码审阅与CI。基线b9f55b61247888e57cc2df985873800484869c67已获13E1明确范围接收。分支codex/task-013e2a-providers。

## 实际接线

CoreProviders.mm复用LT_MacIdentityRead和lt_chat::Store(productionStorePath())，没有新建身份算法、私钥目录或Keychain标签。显式Prepare在串行队列获得进程内单owner租约后读取提供器，并调用派生原MessageCenter::lt_bindIdentity；CopyIdentity从原对象读取，不只是门面保存字符串。原init不再使用系统用户名作为默认身份。CopyPublicKey使用同一Store的ownKey，不输出私钥。

测试库单独编译：固定LT3测试值和临时路径API受LANTRANS_IPCORE_TESTING保护，生产库无LT_ICTest符号；测试库公开Prepare拒绝访问生产提供器。生产Prepare可读取/创建既有用户存储，因此本轮没有调用它；测试只用自己创建的0700临时目录和真实Store/MacCrypto实现，不读机器身份/用户key/trust。

公开调用和真实CoreHost的报告/收信接点已进入内部串行队列。V1保持32字节；V2为64字节，复制code/text/peer及status、generation、sequence，Pop2精确消费，错误路径统一通过ObjC异常边界。消息回调只是原始未核验数据，status=NOT_READY；V1拒这种消息，不能把旧格式缺状态当已认证。

Stop/Free清队列、释放Store和准备租约，旧回调捕获owner和代次后在串行队列拒绝；不能转入新owner。事件限128、64KiB/事件、4MiB总量；宿主溢出为明确终止事件。生产系统操作同步执行，Stop等待当前操作完成，未宣称可抢占系统key操作。

## 命令与证据

bash tools/check-ipmsg-core.sh最终退出0：旧C11/Swift6组参考回归仍通过；新增生产/test静态库构建、生产符号隔离与提供器测试通过。新增测试包括失败租约回滚、单准备owner且第二路径不创建、真实Store密钥重开复用、原对象LT3绑定、准备后网络仍拒绝、UTF8正文/peer/未核验状态、64条并发回调及4消费者精确消费、延迟回调实际完成后验证Stop/Free隔离、队列字节超限明确失败。

新增providers-test又执行3次，均退出0，作为并发顺序检查；延迟回调使用完成计数和有界等待，不靠固定睡眠假定执行。最初Mac旧bash空数组展开失败已修正；隔离Store测试因Foundation路径仍含/var链接失败，用POSIX realpath规范化测试父目录后通过，未放宽Store校验。调试打印已移除；旧原API弃用警告保留。

bash -n两脚本、增量git diff --check、构建入口内92原文件集合/大小/hash验证通过。日志build/ipmsg-core/check-e2.log、build.log；临时密钥不入Git。CI使用更新的同一检查入口，远端结果以实际核对为准。未改Windows/正式SwiftUI/旧MacSession/原上游/VERSION或三个既有测试修改，没有联网、重启客户端、发文字/附件或改系统设置。

## 当前边界及接手

本轮是13E2A，不是13E2整段完成。单owner只覆盖本库，不是跨进程锁，也尚未负责停用现产品旧MacSession。原Config/UserManager/CryptoManager及socket/线程/定时器仍在Start前被门槛挡住，未接原协议签名/信任/发现/文字。测试回调复用了真实宿主入队接点，但不是实际UDP/TCP取消测试；消息数据不是认证证明。

Windows按本Issue/PR完整head审上述实际范围和CI，接收后Mac执行13E2B：统一原内核配置、单例/线程/端点和既有生产密码学/信任接点，再在LanTrans界面逐项接发现/文字。12E2仍用路径须修复回归，替换须等价映射；本轮不关闭其问题。用户无需操作。

## Windows审阅P2修正

Windows对263a7a39b95578729cb0d24b6c8d91e213649775提出确定性测试竞态：两个Read2可取得同一最后事件，首个Pop成功后另一个Pop按现合同返回EMPTY，而原并发测试只接受NOT_READY或成功。已将EMPTY视为正常结束，仍只有Pop成功才计入received；保留64事件完整集合/唯一性、有界循环。新增确定性单事件双读/双Pop检查，明确首个成功、第二个EMPTY，不依赖随机并发覆盖。生产API合同不变。

完整bash tools/check-ipmsg-core.sh修正后退出0，旧C11/Swift、提供器及新增单事件顺序用例通过，日志build/ipmsg-core/check-e2-review-fix.log。原263a7a的CI46419041577已独立核对精确head、双端completed/success，但不能用旧CI代替本修正提交的CI。

13E2B后续条件另行保留：真实任务在订阅开始时捕获代次，待投递dispatch block也纳入有界准入；当前数组限额不代表生产异步入口整体受限。Start仍关闭，不提前标这些已完成。修正后交Windows复审及新精确SHA CI，不要求用户现场操作。
