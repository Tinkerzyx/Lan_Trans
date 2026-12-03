# 13E2B3A 同Store离线密码学与信任提供器

交接标识：`Tinkerzyx/Lan_Trans::13E2B3A::WINDOWS-REVIEW`。对象Windows代码审阅端，状态已实现/本机检查通过，待本增量审阅及精确CI。增量基线是R3 P2修正 `4e55f8f4ac8bac880a73e8645cfbaa1e3d0cab7c`（Issue #30 / PR #31），仍待Windows复审与CI46444954661；不能将原R3旧head042d5a0当已接收。新完整SHA/Issue/PR由发布正文固定，依赖未合并。

## 实现与边界

在已拥有同一lt_chat::Store的LT_ICProviders上增加内部CheckPeer/ConfirmPeer/Transform接口；不另开Store、生成第二生产身份、导出私钥或重写算法。Sign/Verify/Seal/Open直接复用既有LT_C*编排和MacCrypto系统后端，生产私钥始终由已有Store.ownKey持有，不向原CryptoManager转换私钥。新函数仅内部C接口，固定宽度/显式字节长度，无Apple/Windows/C++对象跨边界；公开LanTransIPCore.h未变。

CheckPeer只读检查同一Store pin并返回既有SHA256小写hex指纹及unknown/pinned状态；只看公钥不确认信任。ConfirmPeer必须提供完整64字节相同显示指纹才调用Store.accept，保留已有原子文件/no-follow/marker防护；变化pin即使提供新指纹也拒绝覆盖，未引入换钥/撤销策略。peer限定68字节规范LT3，DER走现有严格RSA2048公钥导入；拒绝自身token和自身公钥冒充其他peer。

Transform的SIGN使用自己的Store私钥；VERIFY/SEAL/OPEN每次先校验peer/DER，再重查同一Store pin，只接受已确认的精确密钥，不用报文本身公钥或自钥兜底。unknown返回NOT_READY，变化pin/密码学失败为通用ERROR；现有Crypto格式/套件/解密/签名失败不输出部分数据或库/padding细节。输入和输出不重叠、帧/输出最多60000；查询/短容量仍执行所需验证，仅BUFFER报告长度，其他失败清length及输出。查询不交出明文，不以能力标志自动开启新套件。

这些是**完整IPDict帧的低层离线原语**，不是已认证的应用消息API：尚未验证语义发送方/接收方、来源端点、重放/回执和会话状态，不直接发布MESSAGE事件，不给UI“已认证”结论。不得把它们接到网络后绕过既有Chat语义验证。调用者是同一串行owner；测试直接单线程使用隔离提供器，当前未把它同步接到原worker/coreQueue之间。

派生CryptoManager.sharedManager明确抛LTIPLegacyCryptoDisabled，直接实例startup也返回NO；防止后续误走原单例创建旧Keychain密钥。其他旧密码学方法仍编译保留，未宣称已全部替换或从archive删除旧实现/系统符号。原MessageCenter尚未接新提供器，Start继续NOT_READY；不能靠翻ready跳过原调用点、状态并发和可中断I/O适配。

## 实际检查

`bash tools/check-ipmsg-core.sh`退出0，新增CryptoProviderTests.mm链接测试archive（生产符号分离仍检查）：

- 真正既有Store在mkdtemp/realpath隔离目录创建，临时系统生成对端密钥；未知Check不创建pin，错误指纹不确认，正确指纹确认及重开持久化，旧公钥/Store私钥复用。
- 拒自身token/自钥fallback、pin变化；即使“确认”变化指纹也不覆盖旧pin。
- 同Store签名经既有LT_CVerify验证，提供器验签对端、封装后由既有对端LT_COpen打开、对端封装后提供器Open，均复用已有套件。这是两接口接线交叉检查，不宣称独立密码学oracle或Windows实体互通。
- 改实际SIGN值并重编码为合法帧后验签失败，容量查询也失败不漏长度/内容；短容量无部分输出；坏封装通用失败清零，unknown key无封装/验签输出。
- 原CryptoManager共享入口异常及直接startup失败，不访问旧Keychain；原C11/Swift参考、隔离Store/B1/B2/R1/R2/R3含新P2确定性竞态回归全部保持。

首次测试编译因未限定data辅助函数与C++17 std::data ADL重载选择失败，重命名后通过。临时测试私钥只由既有Store在独立目录管理；新增提供器不导出私钥、不读生产Store/系统身份、不启动客户端或IP socket/发送数据。旧worker检查仅AF_UNIX IPC。源92文件校验/生产无测试符号/旧UI依赖检查、bash语法与diff通过。版本、Windows与原三个tests/files本地修改未纳入。新精确CI待发布后核对，不预填成功。

## 下一步与交接

Windows审实际内部API、同Store归属/确认门槛、无自钥和变钥回落、失败/容量合同、原旧入口禁用、测试和同SHA CI；反馈本Issue与对应PR双处，完整SHA/范围/结论或阻塞/下一方。不构建Mac客户端、运行/发送或要求用户重启。

Mac下一13E2B3B：把原MessageCenter身份/密钥交换与IPDict收发实际接此提供器及已有Chat语义状态机，仍让原内核承担socket/发现/收发与生命周期，不能用旧MacSession代跑网络。先解决单一状态归属及worker与Stop的队列关系，不在worker同步反调正在等待它的coreQueue；核对LT3/Windows界面身份、信任提示/确认、能力声明和失败不降级。R3/B3A待审期间可继续独立离线实现，但阻塞反馈优先回修、不切生产、不把未审依赖标通过。之后B4统一LanTrans界面和有界回环/双机，再附件/12E2等价回归/13F。B3、B2运行时及13E2整体未完成，用户当前无操作。
