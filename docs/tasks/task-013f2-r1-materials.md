# 13F2-R1 同批自动联系人真机材料

运行代码PR131完整 `81fc076141b3cd7d2e81478247ff4f4426dbb38e` 已由Windows在review6149888737正式接收，无阻塞项。CI46869145972 attempt1双端全部步骤成功（Windows143418374216的21步、Mac143418373508的20步），无失败或跳过。checkout `2683645807b11b033c6a6439969a449bdb266343` 与已审head同tree `22cbe36fb3e8a202d2e1b8ccd08d4ec23a46af81`。无标签初始run46869140104为skipped，不混当通过。

固定包与实际可执行文件hash见[清单](../references/task-013f2-r1-materials.json)。Mac使用本轮 `build/task13f2-r1-ci/mac-extracted/LanTrans.app`；Windows独立从artifact15596858824取GUI材料至新 `build/task13f2-r1-windows/windows-kit`，检查acceptance-build.json/样本和新空work/receive-files。版本仍0.3.4，不能只看版本判断新旧。

## R1.0 换包及READY

唯一交接标识 `Tinkerzyx/Lan_Trans::13F2-R1.0::WINDOWS-SWITCH-READY`，Issue130/PR131，汇总116。用户已要求审阅后继续真机，正常换本批包和合成测试已授权，无需重复泛问。两端正常退出旧实例，核2425释放后从固定包启动；不强杀、不清身份或缓存，不沿用D9 PID/READY。记录本轮路径/hash/PID/当前IPv4、唯一端口、新空接收目录、公开指纹和日志session/基线/导出可用。未知信息标待补，不反推。

## R1.1 先验自动联系人

Mac新包启动后不输入IP，观察局域网联系人自动出现与在线状态。收到Windows本轮新实例READY后点选该行，核原公钥流程；新的信任/系统权限按当次规则处理。先保存诊断基线，双方明确即时ACK后发送固定短文字 `R1.1 Mac → Windows 中文 👋` 和反向 `R1.1 Windows → Mac 收到 👋`，核收件、送达和重复数。未出现联系人或身份异常则收日志，不能转手填IP后仍声称自动发现通过。

## R1.2 文件块和反馈

R1.1通过后沿[下一矩阵卡](task-013f2-next-matrix.md)，只用本批固定gui900、空、17字节、中文名、1MiB。新接收区按方向及用例分开，逐份核实际size/hash；每份先确认接收侧在等本用例，上一终态后下一，120秒内保存，不覆盖现存目标。失败即停并保存两端同offer/requestpacket日志，不自动重发或换用户文件。随后才目录、图片、取消恢复。

本轮资料不改runtime、不构建或重复双端CI，不合并关闭发行。旧D9基本双向PASS及其hash待补边界保留，新界面和本轮矩阵必须按实际结果记录，不能借旧实体结果。结果反馈Issue130和本材料PR并汇总116；Mac统一记录下一owner和唯一动作，用户无需中转Windows指令。

## 当前执行回执（2026-12-02）

Mac agent已独立下载成功CI两份artifact，核外层ZIP size/digest与GitHub一致、Mac内层包及签名、生产符号隔离、Windows manifest/EXE与全部6样本。Mac EXE3364272bytes/hash904d76b519abf0cf21aebcf5827458f41b718147892a41790be45a38206014ab；Windows EXE4275200/hashcbc57dc14c76dc7e40dea6f3232ee81f6c648f62471ced01e16898029ac82a9b。Mac本轮matrix/send复制同6份固定样本并核hash，matrix/receive为空。

旧Mac PID4351已从GUI正常退出，核进程消失且2425无owner；新固定app经CUA启动，实际PID9260/path与清单一致、UDP2425唯一owner，尚未选择目标所以未建立文件TCP lane。真实窗口未输入IP，已自动出现在线Max-Laptop联系人，未自动产生信任/发送。session5EA3501D-B25D-419F-87DF-BBDA7322CFC5、sequence1仅session_start，连接前数字基线存build/task13f2-r1-ci/evidence/mac-browse-baseline.jsonl。

Windows R1.0换包任务已派Issue130/PR131/116，Mac发出本轮EXE交叉核值后尚待新实例READY。上面自动出现联系人的观察不能代替双方新包R1.1文字/文件通过；当前点选、连接后B、双向文字及五份文件均NOT_RUN。下一owner Windows执行端直接完成本轮固定包核验/正常换包并回当前IPv4/PID/path/hash/唯一端口/新空receive/公开指纹/session及日志；Mac收后继续点选联系人、原信任流程及即时用例ACK。用户现在不用手填IP或重传D9文件。

## R1.1 点选连接后基线（2026-12-02）

Windows新实例READY已收[Issue130回执](https://github.com/Tinkerzyx/Lan_Trans/issues/130#issuecomment-7344892799)：PID19416、192.168.1.3、固定新EXE hashcbc57dc14c76dc7e40dea6f3232ee81f6c648f62471ced01e16898029ac82a9b、唯一TCP/UDP2425、新receive空、sessiona5aa9726-60bf-4809-81e2-91a52694bcef。Mac从自动列表点选Max-Laptop，没有手填IP；公开指纹与本轮Windows回执及此前已确认的key相同。工具在接受动作前提示用户更改了窗口，重新读取时已连接/身份确认；未重复点击。

Mac实际读取连接后B：原核state3、admitted40/dropped0、文件请求暂无、日志ok/当前memory_evicted0；UI文件入口可用。UI generation2，原核新core generation1，两者不同不混写；进程9260/session5EA3501D-B25D-419F-87DF-BBDA7322CFC5不变。脱敏本轮B存build/task13f2-r1-ci/evidence/mac-connected-B.jsonl（首次保存sequence1..16）；导出混有跨启动旧session，不把旧记录或旧累计当本轮。

已派 `Tinkerzyx/Lan_Trans::13F2-R1.1::TEXT-ACK-REQUEST` 至[Issue130](https://github.com/Tinkerzyx/Lan_Trans/issues/130#issuecomment-7345491180)及[PR132](https://github.com/Tinkerzyx/Lan_Trans/pull/132#issuecomment-7345491800)，等待Windows本用例即时观察ACK后一次固定文字往返。当前双向文字及固定文件尚未由agent执行，不能预填通过；自动发现→点选→正常连接为已观察。

后续执行调整：文字没有附件的120秒保存限制，且本轮收发已经用户授权；等待观察ACK后仍未收到时，Mac通过真实GUI仅发送一次固定测试文字，界面已显示“送达”并清空草稿。此为Mac→Windows单方向送达观察；Windows固定回信及完整双向核验待补。已明确交Windows核现有收件一次、不要求重发，并只回固定文字一次。文件仍严格待即时保存ACK后再发；未发送任何文件。
