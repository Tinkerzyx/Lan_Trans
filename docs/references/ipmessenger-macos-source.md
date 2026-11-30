# macOS IPMessenger源码来源与复用清单

任务LanTrans/13A；版本0.14.3。用户提供IPMessenger0E3src.tar，SHA256=b000308bd29b6ff9f30bd86dbc26ccd8e7ce33e4dec4d6bb367be8e620c4c070。原始92个文件共3170721字节，保存于upstream/ipmessenger-macos；逐文件路径、大小和SHA256见[ipmessenger-macos-files.json](ipmessenger-macos-files.json)。原始文件未改名或格式整理。

[官方下载页](https://ipmsg.ishwt.net/en/download/)；[官方源包](https://ipmsg.ishwt.net/downloads/IPMessenger0E3src.tar.gz)；[许可原文](https://ipmsg.ishwt.net/en/about/)及[完整许可副本](ipmessenger-macos-LICENSE.txt)。本地tar与官方gzip包需按解包文件内容对比；2026-11-30下载官方gzip包，SHA256=5b91868c32a0339ee20fc904859b5ab3fae961c667688875e022c4163ed2ffa2；两份归档解包后文件路径集合及92个文件SHA256全部一致。

## 模块复用清单

| 模块 | 上游文件 | 当前LanTrans对应 | 拟复用与必要适配 |
| --- | --- | --- | --- |
| 发现 | MessageCenter.m、UserManager.m | shared/engine/Discovery、MacSession | 复用原生广播/用户流程候选；核对LT3身份及离线语义 |
| 身份与信任 | MessageCenter.m、CryptoManager.m、UserInfo.m | MacIdentity、ChatStore、MacCrypto | 沿用LanTrans现有身份/信任，薄适配上游用户对象 |
| 加密聊天 | MessageCenter.m、CryptoManager.m、CryptoCapability.m、RSAPublicKey.m | shared/engine/Chat、Crypto、IPDict | 优先已有验证实现；上游v1作为兼容对照，13C核对编码与签名 |
| 文件 | MessageCenter.m、SendAttachment.m、RecvFile.m | MacFiles、FileWire | 复用任务管理/进度候选；接现有加密请求、授权和文件体合同 |
| 目录 | MessageCenter.m的sendDirectory及目录下载 | FileWire及后续目录功能 | 优先整段流程复用；核对路径、目录边界、取消及空目录 |
| 图片 | RecvClipboard.m、ReceiveControl.m | ImagePreview.swift、MacFiles | 上游剪贴板图片接收显示可复用；不推断双向图片语义，保留受限预览，13C核对图片位和双向流程 |
| UI | AppControl、SendControl、ReceiveControl及XIB | macos中的SwiftUI | 保留可用整块原生UI候选；13D以改动量和交付为依据选择 |
| 配置 | Config.m、PrefControl.m | ChatStore、Mac会话配置 | 原版实验配置隔离；生产保留单一身份与存储 |
| 更新与打包 | Info.plist、Xcode工程、Sparkle引用 | tools/build-macos-app.sh | 构建配置可复用；发布时替换原更新源/公钥和品牌 |

## 依赖与第三方声明

项目使用系统Cocoa/AppKit/Foundation、Security、SystemConfiguration及CommonCrypto；Xcode工程以SPM引用Sparkle，最低2.0.0，当前归档没有Package.resolved，13B已锁定2.10.1及revision，锁文件见ipmessenger-macos-Package.resolved。源码树未捆绑Sparkle实现；13B已保存该版本完整LICENSE，最终分发仍需携带相关通知。

保留resource/Acknowledgement.pdf以及MessageCenter.m内H.Shirouzu的版权注释。13B已读出Acknowledgement.pdf逐项声明并保存文本副本，列有Sparkle及其四类附带组件；最终应用分发须纳入采用模块的通知。顶层BSD不被当作全部第三方依赖或素材许可的替代。原图标资源只保存在上游快照；LanTrans正式品牌继续使用官方资产。

上游源码中定义IPDict能力常量，不等于实现IPDict；当前静态检查未找到该编解码路径。附件TCP处理走传统请求，不能据上游聊天加密推断附件已满足LanTrans保护合同。以上待13C以实际对照确认。本任务不改网络合同、不构建/运行应用。
