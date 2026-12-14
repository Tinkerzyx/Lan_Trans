# MAC-INBOX-01 R4 真机测试卡

标识：MAC-INBOX-01::R4-DEVICE-01。范围是正常密钥设备的后台接收；更换密钥入口未完成，单独验证。用户已确认两端同网可配合。不得清空真实信任库或发送用户大目录来替代本卡。

## 固定 Mac 运行实例

源码6f0c5730d44911557d3151b1dfd561e855297a35，review6330507601已接收R4。
本地候选build/macos-original-core-app/LanTrans.app；执行文件SHA256 61f3ae3b10a15abcb97dabcbc8289d1d1a51eeb5e108505bf3cfd068bd40a289。
2026-12-14通过CUA正常CmdQ旧/Applications实例，启动候选PID62798；实际路径为当前独立worktree的build/macos-original-core-app/LanTrans.app/Contents/MacOS/LanTrans。lsof核仅该PID占TCP LISTEN/UDP2425。窗口是“开始一段局域网对话”，未点击任何联系人，未发测试内容。后续PID随正常重启变化，应重新记录。/Applications安装包未覆盖。

## Windows 先报 READY

无需为了Mac改动跑CI或重编Windows。可沿用已验收Windows运行包，报告其实际source SHA、版本、EXE路径/hash、PID、当前IPv4、唯一2425端口所有者；若源码不同，说明Windows相关代码是否与main776ee40fc68094dd7df98176ef0f4d482d419e26一致。准备新合成样本并列出大小/SHA256；不是直接沿用旧READY。

样本：inbox-r4.txt（几十字节固定文字）；inbox-r4.png（小PNG，走发送图片功能）；inbox-r4-tree（root.txt、empty空目录、nested/child.txt三个条目形态）。Mac保存用新的空目录，不能覆盖已有目标。双方同意READY后用户开始，Windows不得提前offer。

## 用户操作（三轮）

1. Mac保持当前新窗口，不点击Windows联系人。Windows给Mac发送文字“INBOX-R4-01”，随后用“发送图片”发送小PNG。若Mac提示信任设备，仅对自己这台Windows点击信任；原来已记住同密钥则不弹为正常。然后Mac点击Windows联系人：文字/图片应已到达，图片无保存位置询问且可显示。此处不选择普通PNG文件替代图片消息。
2. Mac正常⌘Q退出，再打开同一候选（不是Dock旧安装包），不要点联系人。Windows发送inbox-r4.txt，必须能发出，不能提示对方不支持文件。Mac再点该联系人，选新的保存位置；文件应完整落盘，Windows收到完成。此轮不应重复问信任。
3. 再按同样方式重启Mac候选、保持未选联系人。Windows发送inbox-r4-tree，Mac再点联系人并选新位置保存；核root.txt、nested/child.txt内容与empty目录都在。此轮不应重复问信任。

用户只需报告每轮成功/失败及界面提示；Mac agent收本轮日志，Windows agent核实际落盘hash/目录结构和源样本一致。任一步失败就停在该步，不重复发送、不换大文件、不点历史卡；双方各导出本轮诊断定位offer/request/context。

条件允许的补充：上述完成后，用户通过正常网络设置让Windows换同网IP（不清key/信任），双方记录旧新IP与同一设备标识，再重复一个小文件后台接收。没有方便的换IP条件就记NOT_RUN，不为测试强改网络。两个Windows发送者并发若无第二台设备也记NOT_RUN，已完成的本地双对端正文测试不能冒称真机双发送者。

## 收尾与责任

反馈写Issue158及PR157，标识R4-DEVICE-01、双端runtime SHA/hash/轮次/结果。Mac汇总后继续换key显式重新信任入口；R4正常流程通过不能把该入口标完成。当前不合main、云端CI、发行或覆盖正式安装包。若需要授权/协议修改，提交新完整SHA再复审。

## R5 来信定位补充

用户已报告R4第一轮文字/图片实机收到，并由Mac UI确认消息和图片已保存可见；未以此宣称普通文件、目录或hash矩阵已验收。按用户新规则R5候选将首页第一位已认证来信者自动打开。后续复测第一轮不手点Mac联系人：Windows发一条文字/图片后应自动显示发送人名字和聊天。若有第二台已信任电脑，从另一台发两条内容，应保持当前聊天，另一联系人右侧数字变为2；选择该行后显示内容并清数字。无第二台则该UI真机项NOT_RUN，保留本地两独立peer并发正文/未读验证。不要用克隆身份伪造第二台。普通文件/目录按原卡继续，不复用旧卡。
