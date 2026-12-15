# HISTORY H2: persisted conversation records (2026-12-15)

Task163 / PR164 second stage. User explicitly reported H1 offline/hidden history test passed after installation (source882a187858902f59a9021ed67c65df9e246bf436, exe f4b0456ca570c0973fdc924890ab10b0459c8a0b4dea13a7c07efcfb0a3e58c1). H1 USER-PASS does not validate H2 restart persistence. Installed H1 remains untouched.

Production scene opts into Application Support/LanTrans/History/conversations-v1.json. Other models/tests default to no history store, avoiding production data in automated checks. A 300ms debounced subscription saves presentation records; quit/shutdown flush before closing. Main-thread local JSON IO is bounded by8MiB/500 total records/100 file records/32 peers, trimming oldest data to fit. Records contain text/dates/direction/display name, file status/size/type and completed local paths, never Store pins/keys/tickets/context or runtime generation. Directory0700/file0600, atomic Data.write, regular-file/symlink and size/schema/record validation. No encryption at rest is claimed. Diagnostics retain their numeric-only contract.

Restored devices are offline until discovery observes them. Text uses preserved date/stable storage ID. Files have no live binding, generation0, historical display identity; pending transfers are stored interrupted. Historical save/cancel cannot invoke transport. Saved image references may reload bounded thumbnails through the existing validator; missing local files remain historical references and UI reports removed file. Outgoing historical file cards keep outgoing alignment. Received regular files now preserve local saved paths as well as image paths. Clear current conversation removes its persisted text/completed records without deleting received files or cancelling active transfers.

Corrupt/future-schema/symlink input imports nothing and prevents automatic overwrite. Error banner exposes explicit rebuild: user confirmation retains the old regular file under a UUID unreadable backup and creates a new store from current visible records. No automatic data discard. Writes failing are visible; if the failure is a writable/path condition rather than corrupt-read protection, automatic subsequent saves retry. The rebuild action only operates when loading previously disabled writes. Backups are not automatically deleted and the snapshot store has a single current schema.

Actual tests:
- ModelTests compiled by original-core swiftc command and executed exit0 /tmp/history-h2-model-final.log. Isolated temp store: automatic save; three model reconstructions preserve stable IDs/counts, selected historical text and completed/pending records; peers offline/no file authority; saved path restored, missing file tolerated; clear removes only current peer history; mode0600; unknown schema/corrupt bytes preserved; symlink rejected; explicit rebuild preserves exact corrupt backup; write error visible. Existing H1 and all prior model checks pass. Clear test initially used a non-background FakeClient which correctly refused offline navigation; fixed fixture to match production background mode, no production guard weakened.
- bash tools/check-history-persistence.sh exit0 /tmp/history-h2-process-final.log: actual writer process then two separate reader processes with isolated JSON, no native network startup. Each reader verifies offline restored history and interrupted card with no network/trust call or bound transfer authority.
- Existing background suite exit0 /tmp/history-h2-background.log, four positive/negative processes and two independent encrypted TCP bodies/exact disk data/port recovery. Final changes after that run only added local corruption-rebuild UI and tests, not routing/protocol.
- bash tools/check-original-core-window.sh exit0 /tmp/history-h2-window-final.log (composer/render, drafts, menu-bar). Generated original app build with candidate output only redirected to build/macos-history-h2, exit0 /tmp/history-h2-build-final.log; strict codesign passed; exe SHA256 46147c7b4c84a845e98dc88fc44d0abe21a39add4e3198af7476168d69a3fb82. Version0.4.3 development candidate, no new release bump yet. Functional release must use repository bump script once after accepted batch. git diff --check passed.

NOT_RUN: user physical restart acceptance, cloud build of H1/H2, dedicated concurrent-process writers to one real history store, and broad malformed-record/property fuzzing. Only production single-model writer is intended; existing single instance/network port model remains. No quota-pressure benchmark claimed. Physical H1 reception data is not retroactively migrated from its in-memory process; H2 will first store newly observed/recovered records after its own installation.

Next Windows reviewer: review serialization bounds/schema, stable IDs, snapshot vs live authority, error/clear/rebuild paths and UI; reply Task163/PR164 fullSHA with acceptance/blockers. Mac addresses findings then installs one fixed candidate at user request for send/receive→quit Mac→Windows offline→reopen/view without connection test. No intermediate cloud CI, main merge, installer replacement or real user-history read/write performed by this change's automated checks. Root user three tests/files remain untouched.


### H2 保存失败恢复修正（2026-12-15）

独立复核发现普通写入失败也显示重建按钮，但 rebuildHistoryStorage 的保护条件使其无效。现仅不可读取历史显示确认重建；普通写入失败显示“重试保存”。目标内容相同时也执行权限校正并清除已恢复的旧错误，避免错误横幅一直残留。损坏文件保留/确认备份规则不变。

实际验证：定向 swiftc ModelTests 编译并运行 exit0，/tmp/history-h2-retry-model.log，新增目的地恢复后内容相同仍清错误、0644修正0600及坏文件/写失败恢复入口区分。首次编译受系统模块缓存沙箱限制，旧二进制输出未计作本次成功；指定 build/history-module-cache 后重新编译运行通过。bash tools/check-history-persistence.sh exit0（/tmp/history-h2-retry-process.log），独立写进程与两次读进程；bash tools/check-original-core-window.sh exit0（/tmp/history-h2-retry-window.log）；bash build/history-h2-app.sh candidate exit0（/tmp/history-h2-retry-build.log），strict codesign与git diff --check通过。候选v0.4.3 exe SHA256 2a4c2b75e23cbe6ecebfa09b0e34849e8789de279b33ed1b7bc604189d33e118。未替换已安装H1，H2实机重启/云端检查仍NOT_RUN。

本轮实时读取PR164正式reviews、行内comments与Issue163/PR164会话均无Windows新增审阅，不能冒称已接收。下一owner Windows审阅最终增量，反馈完整SHA与ACCEPTED/阻塞；随后Mac安排用户重启历史实测，再按整批规则融合与一次双端CI。


### H2 P2：正常退出保留历史联系人名称（2026-12-15）

已接收Windows正式review6342695791，审阅a4c6e3688f832011597077f2d5ab441b865ae27c，结论CHANGES_REQUESTED。确认prepareToQuit首次保存后，kind10清discoveredContacts，shutdown再次保存导致非当前文字peer名称退化。ConversationSnapshot现独立保留展示名称，恢复时从HistoryRecord.name装入；保存优先当前认证contact名称，其次snapshot，再退到发现名称。快照仍有32peer上限；仅展示元数据，不保留网络授权或改变离线动作保护。

新增ModelTests覆盖两位不同名称的纯文字peer，选B后prepareToQuit→disconnect→匹配kind10→shutdown，再离线重建核A/B名称和完整文字；恢复历史→仅browse无网络contact→再次正常退出重开也核两名两份文字，且无connect/trust和离线发送能力。先用相同新增测试和还原的旧名称实现编译，实际在ModelTests.swift:247名称断言失败（进程-5，/tmp/history-h2-names-before.log）；修复后定向swiftc编译/执行exit0（/tmp/history-h2-names-model.log）。初次新测试packet写成UInt64编译报错，已按API UInt32更正后重新编译运行，旧二进制未计通过。

bash tools/check-history-persistence.sh exit0 /tmp/history-h2-names-process.log（独立写进程+两次读进程）；bash build/history-h2-app.sh candidate exit0 /tmp/history-h2-names-build.log；strict codesign、git diff --check通过。本轮仅模型和测试增量，不重复此前已过的未变更窗口/网络全套。v0.4.3候选exe SHA256 60310c954b5565a48757b6e8f0220cebaf152cac2a1194800d13fccabfd3bcb7。已安装H1未替换。H2实体重启/最终双端CI仍NOT_RUN，未合并/升版/发行。

下一Windows按最终SHA复审本P2修复及完整退出用例，在任务163和PR164回复ACCEPTED或阻塞。接收后Mac换H2包，用户检查正常退出重开且Windows离线时的名称、文字、图片和完成附件，旧传输不恢复；实体通过后整批融合并仅最终一次双端CI。
