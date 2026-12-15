import SwiftUI
import AppKit
import UniformTypeIdentifiers
import UserNotifications

#if !LANTRANS_WINDOW_RENDER
@MainActor final class Lifecycle: NSObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    static weak var current: Lifecycle?
    weak var model: ChatModel?
    weak var mainWindow: NSWindow?
    private var tray: NSStatusItem?
    override init() { super.init(); Self.current=self }
    func install(_ model: ChatModel) {
        self.model=model;configureTray()
        model.onNotice = { [weak self, weak model] title,body,transfer in
            guard let self,let model else{return}
            let p=model.preferences
            let decision=p.notificationDecision(transfer:transfer)
            if decision.showConversation {self.showWindow()}
            guard decision.requestBanner else {if decision.showConversation && p.playSound {NSSound.beep()};return}
            let content=UNMutableNotificationContent();content.title=title;content.body=p.showPreview ? body : (transfer ? "传输状态已更新" : "收到一条新消息")
            if p.playSound {content.sound = .default}
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:UUID().uuidString,content:content,trigger:nil)) { _ in }
        }
        UNUserNotificationCenter.current().delegate=self
    }
    func configureTray() {
        guard model?.preferences.closeToTray == true else {showWindow();if let tray {NSStatusBar.system.removeStatusItem(tray)};tray=nil;return}
        if tray == nil {
            tray=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
            let icon=Bundle.main.url(forResource:"LanTrans-menubar",withExtension:"png").flatMap {NSImage(contentsOf:$0)}
            icon?.size=NSSize(width:18,height:18)
            icon?.accessibilityDescription="LanTrans"
            icon?.isTemplate=true
            tray?.button?.image=icon
            tray?.button?.toolTip="LanTrans"
            let menu=NSMenu();let show=NSMenuItem(title:"打开 LanTrans",action:#selector(showWindow),keyEquivalent:"");show.target=self;menu.addItem(show)
            menu.addItem(.separator());let quit=NSMenuItem(title:"退出 LanTrans",action:#selector(quitApp),keyEquivalent:"q");quit.target=self;menu.addItem(quit);tray?.menu=menu
        }
    }
    @objc func showWindow() {
        let app=NSApplication.shared
        app.setActivationPolicy(.regular)
        mainWindow?.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps:true)
    }
    private func hideToMenuBar(_ window:NSWindow) {
        // Keep the same window/model and running transport; only change presentation.
        window.orderOut(nil)
        NSApplication.shared.setActivationPolicy(.accessory)
    }
    @objc func closeMainWindow() {
        guard let window=mainWindow else{return}
        if model?.preferences.closeToTray == true {hideToMenuBar(window)} else {window.performClose(nil)}
    }
    @objc func quitApp() { NSApplication.shared.terminate(nil) }
    func windowShouldClose(_ sender:NSWindow)->Bool {if model?.preferences.closeToTray == true {hideToMenuBar(sender);return false};return true}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {showWindow();return true}
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler completion:@escaping(UNNotificationPresentationOptions)->Void) { completion(notification.request.content.sound == nil ? [.banner] : [.banner,.sound]) }

    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,withCompletionHandler completion:@escaping()->Void) {
        Task { @MainActor [weak self] in self?.showWindow();completion() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { model?.preferences.closeToTray != true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        DispatchQueue.main.async { model.prepareToQuit { sender.reply(toApplicationShouldTerminate: true) } }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification: Notification) { model?.shutdown() }
}
#if !LANTRANS_LIFECYCLE_TEST
@main struct LanTransApp: App {
    @NSApplicationDelegateAdaptor(Lifecycle.self) var lifecycle
    @StateObject private var model = ChatModel(historyURL:FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("LanTrans/History/conversations-v1.json"))
    private var title: String { "LanTrans Ver. " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown") }
    var body: some Scene {
        WindowGroup(title) {
            ChatWindow(model: model)
                .frame(minWidth: 840, minHeight: 560)
                .background(MainWindowRegistration())
                .onChange(of:model.preferences.closeToTray) { _ in lifecycle.configureTray() }
                .onAppear {
                    lifecycle.install(model)
                    model.startDiscovery()
#if LANTRANS_GUI_TEST
                    if ProcessInfo.processInfo.arguments.contains("--test-light") || Bundle.main.object(forInfoDictionaryKey: "LanTransTestAppearance") as? String == "light" { NSApplication.shared.appearance = NSAppearance(named: .aqua) }
#endif
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}
#endif
#endif
struct ChatWindow: View {
    private var unavailableFiles: String {
#if LANTRANS_ORIGINAL_CORE
        return "文件与图片功能正在接入"
#else
        return "对端未协商加密文件能力"
#endif
    }
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var model: ChatModel
    @ObservedObject private var inbox:BackgroundInbox
    init(model:ChatModel) {self.model=model;self.inbox=model.inbox}
    @State private var showHistoryRecovery = false
    @State private var showSettings = false
    @State private var showManualAddress = false
    @State private var manualAddress = ""
    @State private var targetingAttachment = false
    private func bubbleFill(_ outgoing: Bool) -> Color {
        colorScheme == .dark
            ? Color(red: 24.0 / 255, green: 62.0 / 255, blue: 118.0 / 255)
            : Color(red: 232.0 / 255, green: 243.0 / 255, blue: 254.0 / 255)
    }
    private func bubbleBorder(_ outgoing: Bool) -> Color {
        (colorScheme == .dark ? Color.white : Color.blue).opacity(outgoing ? 0.14 : 0.10)
    }
    private var bubbleText: Color { colorScheme == .dark ? .white : .primary }
    private var sidebar: some View {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 7) {
                    VStack(alignment: .leading) { Text("LanTrans").font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8); Text("局域网加密聊天").font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
                    Spacer(minLength: 0)
                    if model.supportsDiscovery {
                        Button { model.setVisible(!model.visible) } label: {
                            HStack(spacing: 6) {
                                Text(model.visible ? "在线" : "隐身").font(.system(size: 12, weight: .medium))
                                Image(nsImage: NSImage(named: "PresenceSwitch") ?? NSImage())
                                    .renderingMode(.template).resizable().scaledToFit()
                                    .frame(width: 13, height: 13)
                            }
                            .foregroundColor(model.visible ? Color.accentColor : .secondary)
                            .padding(.horizontal, 6).padding(.vertical, 6)
                            .background(Color.primary.opacity(0.04)).cornerRadius(7)
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(model.changingVisibility)
                            .help(model.visible ? "切换为隐身" : "切换为在线")
                            .accessibilityLabel(model.visible ? "在线，点击切换为隐身" : "隐身，点击切换为在线")
                            .accessibilityIdentifier("visibility")
                    }
                }
                Divider()
                if model.supportsDiscovery {
                    HStack(spacing: 0) {
                        Text("联系人").font(.headline)
                        Spacer()
                        Button { model.refreshContacts() } label: { ApprovedIcon(name: "Refresh") }.buttonStyle(IconHoverStyle()).help("刷新联系人").accessibilityLabel("刷新联系人").disabled(!model.active)
                        Button { manualAddress = ""; showManualAddress = true } label: { ApprovedIcon(name: "AddContact") }
                            .buttonStyle(IconHoverStyle()).help("通过 IP 手动添加联系人")
                            .accessibilityLabel("手动添加联系人").accessibilityIdentifier("add-contact")
                    }
                } else {
                    Text("连接设备").font(.headline)
                    TextField("例如 192.168.1.10", text: $model.ip).textFieldStyle(.roundedBorder).disabled(model.active).accessibilityIdentifier("target-ip")
                    HStack {
                        Button("连接") { model.connect() }.disabled(model.active || model.ip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("connect")
                        Button("断开") { model.disconnect() }.disabled(!model.active).accessibilityIdentifier("disconnect")
                    }
                }
                if !model.supportsDiscovery {
                    HStack { Circle().fill(model.ready ? Color.green : model.active ? Color.orange : Color.secondary).frame(width: 7, height: 7); Text(model.status).font(.callout) }
                    Divider()
                }
                if !model.supportsDiscovery {
                Text("当前设备").font(.caption).foregroundColor(.secondary)
                if let contact = model.contact {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "desktopcomputer").font(.title2).foregroundColor(.accentColor)
                        VStack(alignment: .leading, spacing: 4) { Text(contact.name).font(.headline); Text(model.ready ? "已确认聊天身份" : "等待确认或连接中").font(.caption).foregroundColor(.secondary) }
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.accentColor.opacity(0.08)).cornerRadius(10)
                } else { Text(model.supportsDiscovery ? "从下方选择在线联系人" : "连接后显示实际发现的设备").font(.callout).foregroundColor(.secondary) }
                }
#if LANTRANS_ORIGINAL_CORE
                if model.discoveredContacts.isEmpty { Text("正在寻找同一局域网中的 LanTrans…").font(.caption).foregroundColor(.secondary) }
                ScrollView { LazyVStack(alignment: .leading, spacing: 8) { ForEach(model.discoveredContacts) { row in
                    Button { model.selectContact(row) } label: {
                        HStack(spacing: 8) {
                            Circle().fill(row.online ? (row.away ? Color.orange : Color.green) : Color.secondary).frame(width: 7, height: 7)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name.isEmpty ? "未命名设备" : row.name).font(.callout)
                                Text((row.online ? (row.away ? "离开" : "在线") : "离线") + " · " + row.address).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if let unread = model.unreadByPeer[row.id], unread > 0 {
                                Text(unread > 99 ? "99+" : String(unread)).font(.caption2.bold())
                                    .foregroundColor(.white).padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.accentColor).clipShape(Capsule())
                                    .accessibilityLabel("\(unread) 条未读消息")
                            }
                        }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .background(model.displayedContact?.id == row.id ? Color.accentColor.opacity(0.08) : Color.clear).cornerRadius(8)
                    }.buttonStyle(.plain).disabled(!model.canViewContact).accessibilityIdentifier("contact-" + row.id)
                }.padding(.trailing, 22) } }.padding(.trailing, -22).frame(maxHeight: .infinity)
#endif
                Spacer()
                HStack { Text("最多保留 500 条").font(.caption).foregroundColor(.secondary); Spacer(); Button { model.readLocalIdentity(); showSettings = true } label: { ApprovedIcon(name: "Settings") }.buttonStyle(IconHoverStyle()).help("设置").accessibilityLabel("设置") }
            }.padding(22).frame(width: 212.5).background(Color(nsColor: .windowBackgroundColor))
    }
    private var conversationEntries: [ConversationEntry] {
        ConversationEntry.ordered(messages:model.displayedMessages,files:model.displayedFiles,inboxMessages:inbox.messages,inboxFiles:inbox.attachments,peer:model.displayedContact?.id)
    }
    private var conversation: some View {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text(model.displayedContact?.name ?? "开始一段局域网对话").font(.title3.bold()).lineLimit(1)
                    Spacer()
                    if model.ready && model.viewingConnectedPeer {
                        Text("加密连接").font(.caption).foregroundColor(.secondary)
                        Image(systemName: "lock.shield").foregroundColor(.green)
                    }
                }.padding(.horizontal, 20).padding(.vertical, 12)
                Divider()
                if let error=model.historyError {
                    HStack {
                        Text(error).font(.callout);Spacer()
                        if model.historyRequiresRebuild {
                            Button("重建历史存储") {showHistoryRecovery=true}
                        } else {
                            Button("重试保存") {model.flushHistory()}
                        }
                    }
                        .foregroundColor(.orange).padding(10)
                }
                if let error = model.error { HStack(alignment: .top) { Image(systemName: "exclamationmark.triangle"); Text(error).font(.callout).textSelection(.enabled); Spacer() }.foregroundColor(.orange).padding(14).background(Color.orange.opacity(0.08)) }
                if let error=inbox.error {
                    HStack(alignment:.top) {Image(systemName:"exclamationmark.triangle");Text(error).font(.callout).textSelection(.enabled);Spacer();Button("关闭") {inbox.error=nil}.controlSize(.small)}
                        .foregroundColor(.orange).padding(14).background(Color.orange.opacity(0.08)).accessibilityIdentifier("inbox-error")
                }
                if conversationEntries.isEmpty {
                    VStack(spacing: 14) { Image(systemName: "bubble.left.and.bubble.right").font(.system(size: 42, weight: .light)).foregroundColor(.secondary); Text(model.ready ? "连接已就绪，可以发送消息" : "让两台电脑在同一局域网相遇").font(.headline); Text("连接时自动交换并校验密钥。\n消息与草稿不会写入诊断报告。").font(.callout).multilineTextAlignment(.center).foregroundColor(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 16) {
                                ForEach(conversationEntries) { entry in
                                switch entry {
                                case .inboxMessage, .inboxFile: InboxConversation(inbox:inbox,preferences:model.preferences,entry:entry,online:model.discoveredContacts.contains {$0.id==model.displayedContact?.id && $0.online})
                                case .message(let message):
                                if model.displayedMessages.first(where: { Calendar.current.isDate($0.date, inSameDayAs: message.date) })?.id == message.id { Text(message.date, style: .date).font(.caption2).foregroundColor(.secondary) }
                                HStack { if message.outgoing { Spacer(minLength: 65) }
                                    VStack(alignment: message.outgoing ? .trailing : .leading, spacing: 5) {
                                        Text(message.text).textSelection(.enabled).padding(.horizontal, 12).padding(.vertical, 10)
                                            .foregroundColor(bubbleText).background(bubbleFill(message.outgoing))
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(bubbleBorder(message.outgoing), lineWidth: 1))
                                        HStack(spacing: 7) { Text(message.delivery.isEmpty ? (message.outgoing ? "已发送" : "已收到") : message.delivery); Text("·"); Text(message.date, style: .time) }.font(.caption2).foregroundColor(.secondary)
                                    }
                                    if !message.outgoing { Spacer(minLength: 65) }
                                }.id(message.id)
                                case .file(let file):
                                    HStack {
                                    if file.outgoing { Spacer(minLength: 65) }
                                    VStack(alignment: file.outgoing ? .trailing : .leading, spacing: 5) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                                            HStack(spacing: 8) { ApprovedIcon(name: file.iconName); Text(file.name) }.font(.headline).foregroundColor(bubbleText).textSelection(.enabled).lineLimit(2)
                                            if file.active && file.state != 2 && model.ready {
                                                Spacer(minLength: 8)
                                                Button("取消") { model.fileAction(3, card: file) }.buttonStyle(.bordered).controlSize(.small).font(.caption).tint(bubbleText).help("取消本次传输")
                                            }
                                        }
                                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                                            Text(file.state <= 2 ? file.sizeLabel : file.capacityDetail)
                                            Spacer(minLength: 14)
                                        }.font(.caption).foregroundColor(bubbleText.opacity(0.75))
                                        if let preview = model.previews[file.previewKey] {
                                            Image(decorative: preview.thumbnail.image, scale: 1).resizable().scaledToFit()
                                                .frame(width: min(240, CGFloat(preview.thumbnail.width) * min(1, 180 / CGFloat(max(1, preview.thumbnail.height)))),
                                                       height: min(180, CGFloat(preview.thumbnail.height) * min(1, 240 / CGFloat(max(1, preview.thumbnail.width)))))
                                                .accessibilityLabel("图片缩略图")
                                            Button("查看预览") { model.expandedPreview = preview }
                                        }
                                        if let note = model.previewNotes[file.previewKey] { Text(note).font(.caption).foregroundColor(bubbleText.opacity(0.75)) }
                                        if file.state == 3 && file.total == 0 && file.directory { ProgressView().controlSize(.small) }
                                        else if file.state == 3 {
                                            HStack(spacing: 8) {
                                                ProgressView(value: Double(min(file.completed, file.total)), total: Double(max(1, file.total))).frame(width: 180)
                                                if let percent = file.percentLabel { Text(percent).font(.caption).monospacedDigit().foregroundColor(bubbleText.opacity(0.75)) }
                                            }
                                        }
                                        if file.state == 2 && model.ready {
                                            HStack { Button(file.directory ? "保存文件夹…" : "保存文件…") { saveFile(file) }; Button("拒绝") { model.fileAction(4, card: file) } }
                                        }
                                    }.frame(maxWidth: 352, alignment: .leading).fixedSize(horizontal: true, vertical: false).padding(12)
                                        .background(bubbleFill(file.outgoing)).clipShape(RoundedRectangle(cornerRadius: 10))
                                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(bubbleBorder(file.outgoing), lineWidth: 1))
                                    HStack(spacing: 5) { Text(file.label); Text("·"); Text(file.date, style: .time) }.font(.caption2).foregroundColor(.secondary)
                                    }
                                    if !file.outgoing { Spacer(minLength: 65) }
                                    }.frame(maxWidth: .infinity, alignment: file.outgoing ? .trailing : .leading).id("file-\(file.id)")
                                }
                                }
                            }.padding(20)
                        }.onChange(of: model.files.count) { _ in if let id = model.files.last?.id { proxy.scrollTo("file-\(id)", anchor: .bottom) } }.onChange(of: model.messages.count) { _ in if let id = model.messages.last?.id { proxy.scrollTo(id, anchor: .bottom) } }
                    }
                }
                Divider()
                VStack(spacing: 10) {
                    if !model.pendingAttachments.isEmpty {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text("待发送附件 · \(model.pendingAttachments.count) 项").font(.caption.bold())
                                Spacer()
                                if model.sendingAttachments { Button("暂停后续发送") { model.pauseAttachments() } }
                                else { Button("清空") { model.clearAttachments() }.disabled(model.attachmentEditingLocked) }
                            }
                            ScrollView {
                                VStack(spacing: 7) {
                                    ForEach(model.pendingAttachments) { item in
                                        HStack(spacing: 9) {
                                            ApprovedIcon(name: FileCard.iconName(item.url.lastPathComponent, directory: item.directory)).foregroundColor(.accentColor)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.url.lastPathComponent).lineLimit(2)
                                                Text(item.directory ? "文件夹" : ByteCountFormatter.string(fromByteCount: item.bytes ?? 0, countStyle: .file)).font(.caption2).foregroundColor(.secondary)
                                            }
                                            Spacer()
                                            Button("移除") { model.removeAttachment(item.id) }.disabled(model.attachmentEditingLocked)
                                        }.help(item.url.path)
                                    }
                                }
                            }.frame(height: min(130, CGFloat(model.pendingAttachments.count) * 48))
                        }.padding(10).background(Color.primary.opacity(0.04)).cornerRadius(8)
                    }
                    MessageComposer(text: $model.draft, send: { model.sendComposition() }, dropFiles: dropURLs).frame(minHeight: 64, maxHeight: 120).padding(5).background(Color(nsColor: .textBackgroundColor)).overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.secondary.opacity(0.2))).accessibilityIdentifier("message-draft")
                    HStack { Button { chooseFile() } label: { ApprovedIcon(name: "FileAdd") }.buttonStyle(IconHoverStyle()).help("选择文件…").accessibilityLabel("选择文件…").disabled(!model.canOfferFile); Button { chooseDirectory() } label: { ApprovedIcon(name: "FolderAdd") }.buttonStyle(IconHoverStyle()).help("选择文件夹…").accessibilityLabel("选择文件夹…").disabled(!model.canOfferDirectory); Button { chooseImage() } label: { ApprovedIcon(name: "ImageAdd") }.buttonStyle(IconHoverStyle()).help("发送图片…").accessibilityLabel("发送图片…").disabled(!model.canOfferImage); Text(model.draftBytes > 16384 ? "超过 16 KiB，请缩短内容后发送" : "Enter 发送 · Ctrl＋Enter 换行").font(.caption).foregroundColor(model.draftBytes > 16384 ? .orange : .secondary); Spacer(); Button("发送") { model.sendComposition() }.buttonStyle(.borderedProminent).disabled(!model.canSendComposition).accessibilityIdentifier("send") }
                if let notice = model.fileContextNotice { Text(notice).font(.caption).foregroundColor(.orange) }
                Text(!model.ready ? "连接后可发送文件" : !model.fileSupported ? unavailableFiles : model.fileBusy ? "附件按列表顺序发送；可继续文字聊天" : (model.canOfferImage ? "普通文件 ≤64 GiB · 图片 ≤50 MiB · 不覆盖现存文件" : (model.canOfferDirectory ? "文件/文件夹 ≤64 GiB · 不覆盖现存目标" : "普通文件 ≤64 GiB · 不覆盖现存文件"))).font(.caption2).foregroundColor(.secondary)
                }.padding(20)
            }.frame(minWidth: 520).background(Color(nsColor: .textBackgroundColor))
                .onDrop(of: [UTType.fileURL.identifier], isTargeted: $targetingAttachment, perform: dropProviders)
                .overlay(Group {
                    if targetingAttachment {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12).fill(Color.accentColor.opacity(0.10))
                            RoundedRectangle(cornerRadius: 12).stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [7]))
                            Text(model.canOfferFile ? "松开添加到待发送列表" : "请先连接联系人并完成当前传输")
                                .padding(14).background(Color(nsColor: .windowBackgroundColor)).cornerRadius(9)
                        }.padding(8).allowsHitTesting(false)
                    }
                })
    }
    var body: some View {
        HSplitView {
            sidebar
            conversation
        }
        .background(InitialWindowFocus())
        .alert("重建历史存储？",isPresented:$showHistoryRecovery) {
            Button("取消",role:.cancel) {}
            Button("保留原文件并重建") {model.rebuildHistoryStorage()}
        } message: {Text("无法读取的原文件会保留为备份，再保存当前可见记录；不会删除已接收文件。")}

        .sheet(item: Binding(get:{model.trustOffer ?? inbox.trustOffer},set:{_ in})) { offer in
            TrustDialog(offer:offer) { accept in if offer.binding?.background==true {inbox.confirm(offer,accept:accept)}else{model.confirm(offer,accept:accept)} }.interactiveDismissDisabled()
        }
        .background(OverlayScrollbars())
        .sheet(isPresented: $showSettings) { MacSettingsView(model:model) }
        .sheet(isPresented: $showManualAddress) {
            VStack(alignment: .leading, spacing: 16) {
                Text("手动添加联系人").font(.title2.bold())
                Text("通常会自动发现附近设备。未找到时，可填写对方的局域网 IPv4 地址。").foregroundColor(.secondary)
                TextField("例如 192.168.1.10", text: $manualAddress).textFieldStyle(.roundedBorder).accessibilityIdentifier("target-ip")
                if !model.canSelectContact { Text("请先完成或取消当前文件传输。").font(.caption).foregroundColor(.secondary) }
                if !model.draft.isEmpty { Text("请先发送或清空当前草稿，再连接其他联系人。").font(.caption).foregroundColor(.secondary) }
                HStack {
                    Button("取消") { showManualAddress = false }.keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("添加并连接") {
                        model.ip = manualAddress.trimmingCharacters(in: .whitespacesAndNewlines)
                        showManualAddress = false
                        DispatchQueue.main.async { model.connectManually() }
                    }.disabled(!model.canSelectContact || !model.draft.isEmpty || manualAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .keyboardShortcut(.defaultAction).accessibilityIdentifier("connect")
                }
            }.padding(24).frame(width: 380)
        }
        .sheet(item: $model.expandedPreview) { preview in
            VStack(spacing: 16) {
                Text("图片预览（GIF 为首帧）").font(.headline)
                Image(decorative: preview.thumbnail.image, scale: 1).resizable().scaledToFit().frame(maxWidth: 512, maxHeight: 512)
                Text("原始尺寸 \(preview.thumbnail.width) × \(preview.thumbnail.height) · 预览最长边 512").font(.caption).foregroundColor(.secondary)
                Button("关闭") { model.expandedPreview = nil }
            }.padding(24).frame(width: 560)
        }
        .sheet(isPresented: $model.showDiagnostics) { VStack(alignment: .leading, spacing: 14) { Text("诊断详情").font(.title2.bold()); Text("包含传输阶段、错误码和能力编号，不含身份、密钥或文件内容。").foregroundColor(.secondary); ScrollView { Text(model.diagnostics).font(.system(.caption, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }; HStack { Button("导出脱敏报告…") { exportReport() }; Spacer(); Button("关闭") { model.showDiagnostics = false } } }.padding(24).frame(width: 620, height: 470) }
    }
    private func dropProviders(_ providers: [NSItemProvider]) -> Bool {
        guard !providers.isEmpty, providers.count <= 100,
              let source = model.captureFileSource(), !model.sendingAttachments else { return false }
        var urls = [URL?](repeating: nil, count: providers.count)
        var remaining = providers.count
        for (index, provider) in providers.enumerated() {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data { url = URL(dataRepresentation: data, relativeTo: nil) }
                else { url = item as? URL }
                DispatchQueue.main.async {
                    urls[index] = url; remaining -= 1
                    if remaining == 0 {
                        guard urls.allSatisfy({ $0 != nil }) else { model.error = "部分拖入项目无法读取，请重新选择。"; return }
                        model.stageAttachments(urls.compactMap { $0 }, source: source)
                    }
                }
            }
        }
        return true
    }
    private func dropURLs(_ urls: [URL]) -> Bool {
        guard let source = model.captureFileSource(), !model.sendingAttachments else { return false }
        model.stageAttachments(urls, source: source)
        return true
    }
    private func chooseFile() {
        guard let source = model.captureFileSource() else { return }
        let panel = NSOpenPanel(); panel.resolvesAliases = false; panel.allowedContentTypes = []; panel.treatsFilePackagesAsDirectories = false; panel.canChooseDirectories = false; panel.canChooseFiles = true; panel.allowsMultipleSelection = true
        panel.begin { result in guard result == .OK else { return }; model.stageAttachments(panel.urls, source: source) }
    }
    private func chooseDirectory() {
        guard model.canOfferDirectory, let source = model.captureFileSource() else { return }
        let panel = NSOpenPanel(); panel.resolvesAliases = false; panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.allowsMultipleSelection = true
        panel.begin { result in guard result == .OK else { return }; model.stageAttachments(panel.urls, source: source) }
    }
    private func chooseImage() {
        guard let selection = model.captureImageSelection() else { return }
        let panel = NSOpenPanel(); panel.resolvesAliases = false; panel.canChooseDirectories = false; panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.png, .jpeg, .gif, .bmp]
        panel.begin { result in guard result == .OK, let url = panel.url else { return }; model.sendImage(url, selection: selection) }
    }
    private func saveFile(_ file: FileCard) {
        let destination=URL(fileURLWithPath:model.preferences.receiveDirectory).appendingPathComponent(file.name)
        if !model.preferences.askDirectory {
            guard !FileManager.default.fileExists(atPath:destination.path) else {model.error="目标已存在，请更换保存位置或开启每次选择保存目录。";return}
            model.fileAction(2,card:file,path:destination.path);return
        }
        let panel = NSSavePanel(); panel.directoryURL=URL(fileURLWithPath:model.preferences.receiveDirectory); panel.nameFieldStringValue = file.name; panel.message = file.directory ? "请选择未存在的新文件夹名；LanTrans 不覆盖现存目录。" : "请选择未存在的新文件名；LanTrans 不覆盖现存文件。"
        panel.begin { result in guard result == .OK, let url = panel.url else { return }; guard file.generation == model.generation else { return }; model.fileAction(2, card: file, path: url.path) }
    }
    private func exportReport() {
        let panel = NSSavePanel(); panel.nameFieldStringValue = "LanTrans-diagnostics.txt"
        panel.begin { result in guard result == .OK, let url = panel.url else { return }; let text = model.diagnostics; DispatchQueue.global(qos: .utility).async { do { try text.write(to: url, atomically: true, encoding: .utf8) } catch { DispatchQueue.main.async { model.error = "报告未能保存，请选择可写的位置。" } } } }
    }
}
struct TrustDialog: View {
    let offer: TrustOffer
    let answer: (Bool) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("是否信任此设备？", systemImage: "lock.shield").font(.title2.bold())
            Text("设备：\(offer.peer)")
            Text("信任后将记住这台设备，后续不再重复询问。符合规则的图片会自动缓存，其他附件仍由你选择保存位置。").foregroundColor(.secondary)
            DisclosureGroup("设备密钥详情") {Text(offer.fingerprint).font(.system(.caption,design:.monospaced)).textSelection(.enabled)}
            HStack { Button("复制指纹") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(offer.fingerprint, forType: .string) }; Spacer(); Button("拒绝") { answer(false) }.keyboardShortcut(.cancelAction); Button("信任此设备") { answer(true) }.accessibilityIdentifier("accept-trust") }
        }.padding(26).frame(width: 560).fixedSize(horizontal: false, vertical: true)
    }
}

// Clear only the initial automatic responder; later user clicks keep normal focus.
private struct InitialWindowFocus: NSViewRepresentable {
    final class FocusView: NSView {
        private var initialized = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard !initialized, let window = window else { return }
            initialized = true
            window.initialFirstResponder = nil
            DispatchQueue.main.async { [weak window] in
                window?.makeFirstResponder(window)
            }
        }
    }
    func makeNSView(context: Context) -> FocusView { FocusView() }
    func updateNSView(_ nsView: FocusView, context: Context) {}
}

struct MessageComposer: NSViewRepresentable {
    @Binding var text: String
    let send: () -> Void
    let dropFiles: ([URL]) -> Bool
    final class Editor: NSTextView {
        var sendMessage: (() -> Void)?
        var dropFiles: (([URL]) -> Bool)?
        private func fileURLs(_ sender: NSDraggingInfo) -> [URL]? {
            sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        }
        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            if let urls = fileURLs(sender), !urls.isEmpty { return .copy }
            return super.draggingEntered(sender)
        }
        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { draggingEntered(sender) }
        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            if let urls = fileURLs(sender), !urls.isEmpty { return dropFiles?(urls) ?? false }
            return super.performDragOperation(sender)
        }
        override func keyDown(with event: NSEvent) {
            guard event.keyCode == 36 || event.keyCode == 76 else {
                super.keyDown(with: event); return
            }
            // Let the input method consume Return while choosing/composing text.
            guard !hasMarkedText() else { super.keyDown(with: event); return }
            if event.modifierFlags.contains(.control) {
                insertText("\n", replacementRange: selectedRange())
            } else {
                sendMessage?()
            }
        }
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MessageComposer
        init(_ parent: MessageComposer) { self.parent = parent }
        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? NSTextView else { return }
            parent.text = editor.string
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        scroll.verticalScroller?.controlSize = .small
        scroll.drawsBackground = false
        let editor = Editor()
        editor.isRichText = false
        editor.font = .systemFont(ofSize: NSFont.systemFontSize)
        editor.textColor = .textColor
        editor.drawsBackground = false
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainerInset = NSSize(width: 3, height: 3)
        editor.delegate = context.coordinator
        editor.string = text
        editor.sendMessage = send
        editor.dropFiles = dropFiles
        editor.setAccessibilityIdentifier("message-draft")
        editor.registerForDraggedTypes([.fileURL])
        scroll.documentView = editor
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let editor = scroll.documentView as? Editor else { return }
        editor.sendMessage = send
        editor.dropFiles = dropFiles
        if editor.string != text && !editor.hasMarkedText() { editor.string = text }
    }
}

// BEGIN APPROVED VECTOR GEOMETRY
private struct ApprovedGeometry: Shape {
 let name: String; let index: Int
 func path(in rect: CGRect) -> Path {
 var p = Path()
 switch name + String(index) {
 case "Image0":
 p.move(to: CGPoint(x: 168, y: 27))
 p.addLine(to: CGPoint(x: 282, y: 27))
 p.addLine(to: CGPoint(x: 288, y: 30))
 p.addLine(to: CGPoint(x: 292, y: 35))
 p.addLine(to: CGPoint(x: 293, y: 48))
 p.addLine(to: CGPoint(x: 287, y: 56))
 p.addLine(to: CGPoint(x: 280, y: 59))
 p.addLine(to: CGPoint(x: 168, y: 59))
 p.addLine(to: CGPoint(x: 134, y: 64))
 p.addLine(to: CGPoint(x: 113, y: 71))
 p.addLine(to: CGPoint(x: 107, y: 74))
 p.addLine(to: CGPoint(x: 106, y: 76))
 p.addLine(to: CGPoint(x: 102, y: 77))
 p.addLine(to: CGPoint(x: 98, y: 81))
 p.addLine(to: CGPoint(x: 96, y: 81))
 p.addLine(to: CGPoint(x: 91, y: 87))
 p.addLine(to: CGPoint(x: 89, y: 87))
 p.addLine(to: CGPoint(x: 86, y: 90))
 p.addLine(to: CGPoint(x: 86, y: 92))
 p.addLine(to: CGPoint(x: 81, y: 96))
 p.addLine(to: CGPoint(x: 81, y: 98))
 p.addLine(to: CGPoint(x: 77, y: 102))
 p.addLine(to: CGPoint(x: 76, y: 106))
 p.addLine(to: CGPoint(x: 74, y: 107))
 p.addLine(to: CGPoint(x: 71, y: 113))
 p.addLine(to: CGPoint(x: 65, y: 130))
 p.addLine(to: CGPoint(x: 59, y: 168))
 p.addLine(to: CGPoint(x: 59, y: 345))
 p.addLine(to: CGPoint(x: 65, y: 379))
 p.addLine(to: CGPoint(x: 67, y: 379))
 p.addLine(to: CGPoint(x: 77, y: 371))
 p.addLine(to: CGPoint(x: 82, y: 369))
 p.addLine(to: CGPoint(x: 83, y: 367))
 p.addLine(to: CGPoint(x: 85, y: 367))
 p.addLine(to: CGPoint(x: 87, y: 364))
 p.addLine(to: CGPoint(x: 91, y: 363))
 p.addLine(to: CGPoint(x: 93, y: 360))
 p.addLine(to: CGPoint(x: 95, y: 360))
 p.addLine(to: CGPoint(x: 108, y: 350))
 p.addLine(to: CGPoint(x: 110, y: 350))
 p.addLine(to: CGPoint(x: 120, y: 342))
 p.addLine(to: CGPoint(x: 125, y: 340))
 p.addLine(to: CGPoint(x: 126, y: 338))
 p.addLine(to: CGPoint(x: 128, y: 338))
 p.addLine(to: CGPoint(x: 132, y: 334))
 p.addLine(to: CGPoint(x: 134, y: 334))
 p.addLine(to: CGPoint(x: 147, y: 324))
 p.addLine(to: CGPoint(x: 155, y: 320))
 p.addLine(to: CGPoint(x: 156, y: 318))
 p.addLine(to: CGPoint(x: 174, y: 311))
 p.addLine(to: CGPoint(x: 196, y: 310))
 p.addLine(to: CGPoint(x: 206, y: 312))
 p.addLine(to: CGPoint(x: 222, y: 319))
 p.addLine(to: CGPoint(x: 227, y: 324))
 p.addLine(to: CGPoint(x: 229, y: 324))
 p.addLine(to: CGPoint(x: 234, y: 330))
 p.addLine(to: CGPoint(x: 236, y: 330))
 p.addLine(to: CGPoint(x: 238, y: 333))
 p.addLine(to: CGPoint(x: 244, y: 336))
 p.addLine(to: CGPoint(x: 255, y: 338))
 p.addLine(to: CGPoint(x: 267, y: 336))
 p.addLine(to: CGPoint(x: 273, y: 333))
 p.addLine(to: CGPoint(x: 275, y: 330))
 p.addLine(to: CGPoint(x: 277, y: 330))
 p.addLine(to: CGPoint(x: 282, y: 324))
 p.addLine(to: CGPoint(x: 284, y: 324))
 p.addLine(to: CGPoint(x: 289, y: 318))
 p.addLine(to: CGPoint(x: 291, y: 318))
 p.addLine(to: CGPoint(x: 296, y: 312))
 p.addLine(to: CGPoint(x: 298, y: 312))
 p.addLine(to: CGPoint(x: 303, y: 306))
 p.addLine(to: CGPoint(x: 305, y: 306))
 p.addLine(to: CGPoint(x: 317, y: 294))
 p.addLine(to: CGPoint(x: 319, y: 294))
 p.addLine(to: CGPoint(x: 324, y: 288))
 p.addLine(to: CGPoint(x: 326, y: 288))
 p.addLine(to: CGPoint(x: 345, y: 270))
 p.addLine(to: CGPoint(x: 347, y: 270))
 p.addLine(to: CGPoint(x: 360, y: 257))
 p.addLine(to: CGPoint(x: 362, y: 257))
 p.addLine(to: CGPoint(x: 369, y: 250))
 p.addLine(to: CGPoint(x: 383, y: 243))
 p.addLine(to: CGPoint(x: 396, y: 240))
 p.addLine(to: CGPoint(x: 419, y: 241))
 p.addLine(to: CGPoint(x: 435, y: 247))
 p.addLine(to: CGPoint(x: 453, y: 261))
 p.addLine(to: CGPoint(x: 454, y: 207))
 p.addLine(to: CGPoint(x: 461, y: 199))
 p.addLine(to: CGPoint(x: 472, y: 197))
 p.addLine(to: CGPoint(x: 479, y: 200))
 p.addLine(to: CGPoint(x: 485, y: 208))
 p.addLine(to: CGPoint(x: 485, y: 344))
 p.addLine(to: CGPoint(x: 481, y: 376))
 p.addLine(to: CGPoint(x: 474, y: 402))
 p.addLine(to: CGPoint(x: 462, y: 427))
 p.addLine(to: CGPoint(x: 443, y: 450))
 p.addLine(to: CGPoint(x: 441, y: 450))
 p.addLine(to: CGPoint(x: 437, y: 455))
 p.addLine(to: CGPoint(x: 435, y: 455))
 p.addLine(to: CGPoint(x: 433, y: 458))
 p.addLine(to: CGPoint(x: 423, y: 463))
 p.addLine(to: CGPoint(x: 422, y: 465))
 p.addLine(to: CGPoint(x: 407, y: 472))
 p.addLine(to: CGPoint(x: 404, y: 472))
 p.addLine(to: CGPoint(x: 402, y: 474))
 p.addLine(to: CGPoint(x: 392, y: 476))
 p.addLine(to: CGPoint(x: 389, y: 478))
 p.addLine(to: CGPoint(x: 364, y: 483))
 p.addLine(to: CGPoint(x: 344, y: 485))
 p.addLine(to: CGPoint(x: 157, y: 484))
 p.addLine(to: CGPoint(x: 123, y: 478))
 p.addLine(to: CGPoint(x: 92, y: 466))
 p.addLine(to: CGPoint(x: 91, y: 464))
 p.addLine(to: CGPoint(x: 85, y: 462))
 p.addLine(to: CGPoint(x: 77, y: 455))
 p.addLine(to: CGPoint(x: 75, y: 455))
 p.addLine(to: CGPoint(x: 71, y: 450))
 p.addLine(to: CGPoint(x: 69, y: 450))
 p.addLine(to: CGPoint(x: 57, y: 437))
 p.addLine(to: CGPoint(x: 57, y: 435))
 p.addLine(to: CGPoint(x: 54, y: 433))
 p.addLine(to: CGPoint(x: 49, y: 423))
 p.addLine(to: CGPoint(x: 47, y: 422))
 p.addLine(to: CGPoint(x: 40, y: 407))
 p.addLine(to: CGPoint(x: 40, y: 404))
 p.addLine(to: CGPoint(x: 38, y: 402))
 p.addLine(to: CGPoint(x: 36, y: 392))
 p.addLine(to: CGPoint(x: 34, y: 389))
 p.addLine(to: CGPoint(x: 29, y: 364))
 p.addLine(to: CGPoint(x: 27, y: 344))
 p.addLine(to: CGPoint(x: 27, y: 168))
 p.addLine(to: CGPoint(x: 31, y: 136))
 p.addLine(to: CGPoint(x: 36, y: 116))
 p.addLine(to: CGPoint(x: 42, y: 103))
 p.addLine(to: CGPoint(x: 42, y: 100))
 p.addLine(to: CGPoint(x: 54, y: 79))
 p.addLine(to: CGPoint(x: 62, y: 71))
 p.addLine(to: CGPoint(x: 62, y: 69))
 p.addLine(to: CGPoint(x: 79, y: 54))
 p.addLine(to: CGPoint(x: 100, y: 42))
 p.addLine(to: CGPoint(x: 103, y: 42))
 p.addLine(to: CGPoint(x: 116, y: 36))
 p.addLine(to: CGPoint(x: 136, y: 31))
 p.closeSubpath()
 p.move(to: CGPoint(x: 184, y: 112))
 p.addLine(to: CGPoint(x: 199, y: 112))
 p.addLine(to: CGPoint(x: 209, y: 114))
 p.addLine(to: CGPoint(x: 227, y: 123))
 p.addLine(to: CGPoint(x: 237, y: 132))
 p.addLine(to: CGPoint(x: 237, y: 134))
 p.addLine(to: CGPoint(x: 242, y: 139))
 p.addLine(to: CGPoint(x: 250, y: 159))
 p.addLine(to: CGPoint(x: 250, y: 182))
 p.addLine(to: CGPoint(x: 246, y: 195))
 p.addLine(to: CGPoint(x: 242, y: 200))
 p.addLine(to: CGPoint(x: 241, y: 204))
 p.addLine(to: CGPoint(x: 229, y: 217))
 p.addLine(to: CGPoint(x: 224, y: 219))
 p.addLine(to: CGPoint(x: 223, y: 221))
 p.addLine(to: CGPoint(x: 213, y: 226))
 p.addLine(to: CGPoint(x: 202, y: 229))
 p.addLine(to: CGPoint(x: 182, y: 229))
 p.addLine(to: CGPoint(x: 174, y: 227))
 p.addLine(to: CGPoint(x: 155, y: 217))
 p.addLine(to: CGPoint(x: 143, y: 204))
 p.addLine(to: CGPoint(x: 142, y: 200))
 p.addLine(to: CGPoint(x: 138, y: 195))
 p.addLine(to: CGPoint(x: 134, y: 182))
 p.addLine(to: CGPoint(x: 134, y: 159))
 p.addLine(to: CGPoint(x: 137, y: 149))
 p.addLine(to: CGPoint(x: 144, y: 136))
 p.addLine(to: CGPoint(x: 152, y: 127))
 p.addLine(to: CGPoint(x: 154, y: 127))
 p.addLine(to: CGPoint(x: 163, y: 119))
 p.closeSubpath()
 p.move(to: CGPoint(x: 188, y: 144))
 p.addLine(to: CGPoint(x: 177, y: 148))
 p.addLine(to: CGPoint(x: 169, y: 156))
 p.addLine(to: CGPoint(x: 165, y: 168))
 p.addLine(to: CGPoint(x: 166, y: 178))
 p.addLine(to: CGPoint(x: 171, y: 188))
 p.addLine(to: CGPoint(x: 178, y: 194))
 p.addLine(to: CGPoint(x: 186, y: 197))
 p.addLine(to: CGPoint(x: 199, y: 197))
 p.addLine(to: CGPoint(x: 209, y: 192))
 p.addLine(to: CGPoint(x: 215, y: 185))
 p.addLine(to: CGPoint(x: 219, y: 173))
 p.addLine(to: CGPoint(x: 218, y: 163))
 p.addLine(to: CGPoint(x: 215, y: 156))
 p.addLine(to: CGPoint(x: 207, y: 148))
 p.addLine(to: CGPoint(x: 197, y: 144))
 p.closeSubpath()
 p.move(to: CGPoint(x: 400, y: 272))
 p.addLine(to: CGPoint(x: 392, y: 274))
 p.addLine(to: CGPoint(x: 385, y: 278))
 p.addLine(to: CGPoint(x: 367, y: 295))
 p.addLine(to: CGPoint(x: 365, y: 295))
 p.addLine(to: CGPoint(x: 360, y: 301))
 p.addLine(to: CGPoint(x: 358, y: 301))
 p.addLine(to: CGPoint(x: 352, y: 308))
 p.addLine(to: CGPoint(x: 350, y: 308))
 p.addLine(to: CGPoint(x: 346, y: 313))
 p.addLine(to: CGPoint(x: 344, y: 313))
 p.addLine(to: CGPoint(x: 331, y: 326))
 p.addLine(to: CGPoint(x: 329, y: 326))
 p.addLine(to: CGPoint(x: 324, y: 332))
 p.addLine(to: CGPoint(x: 322, y: 332))
 p.addLine(to: CGPoint(x: 311, y: 343))
 p.addLine(to: CGPoint(x: 309, y: 343))
 p.addLine(to: CGPoint(x: 303, y: 350))
 p.addLine(to: CGPoint(x: 301, y: 350))
 p.addLine(to: CGPoint(x: 297, y: 355))
 p.addLine(to: CGPoint(x: 295, y: 355))
 p.addLine(to: CGPoint(x: 293, y: 358))
 p.addLine(to: CGPoint(x: 291, y: 358))
 p.addLine(to: CGPoint(x: 283, y: 364))
 p.addLine(to: CGPoint(x: 280, y: 364))
 p.addLine(to: CGPoint(x: 272, y: 368))
 p.addLine(to: CGPoint(x: 259, y: 370))
 p.addLine(to: CGPoint(x: 239, y: 368))
 p.addLine(to: CGPoint(x: 224, y: 362))
 p.addLine(to: CGPoint(x: 203, y: 345))
 p.addLine(to: CGPoint(x: 193, y: 342))
 p.addLine(to: CGPoint(x: 183, y: 342))
 p.addLine(to: CGPoint(x: 170, y: 347))
 p.addLine(to: CGPoint(x: 166, y: 351))
 p.addLine(to: CGPoint(x: 164, y: 351))
 p.addLine(to: CGPoint(x: 154, y: 359))
 p.addLine(to: CGPoint(x: 149, y: 361))
 p.addLine(to: CGPoint(x: 148, y: 363))
 p.addLine(to: CGPoint(x: 146, y: 363))
 p.addLine(to: CGPoint(x: 144, y: 366))
 p.addLine(to: CGPoint(x: 142, y: 366))
 p.addLine(to: CGPoint(x: 141, y: 368))
 p.addLine(to: CGPoint(x: 136, y: 370))
 p.addLine(to: CGPoint(x: 126, y: 378))
 p.addLine(to: CGPoint(x: 121, y: 380))
 p.addLine(to: CGPoint(x: 120, y: 382))
 p.addLine(to: CGPoint(x: 118, y: 382))
 p.addLine(to: CGPoint(x: 108, y: 390))
 p.addLine(to: CGPoint(x: 103, y: 392))
 p.addLine(to: CGPoint(x: 102, y: 394))
 p.addLine(to: CGPoint(x: 100, y: 394))
 p.addLine(to: CGPoint(x: 99, y: 396))
 p.addLine(to: CGPoint(x: 94, y: 398))
 p.addLine(to: CGPoint(x: 93, y: 400))
 p.addLine(to: CGPoint(x: 79, y: 408))
 p.addLine(to: CGPoint(x: 78, y: 411))
 p.addLine(to: CGPoint(x: 82, y: 415))
 p.addLine(to: CGPoint(x: 82, y: 417))
 p.addLine(to: CGPoint(x: 95, y: 430))
 p.addLine(to: CGPoint(x: 103, y: 434))
 p.addLine(to: CGPoint(x: 104, y: 436))
 p.addLine(to: CGPoint(x: 127, y: 446))
 p.addLine(to: CGPoint(x: 157, y: 452))
 p.addLine(to: CGPoint(x: 344, y: 453))
 p.addLine(to: CGPoint(x: 369, y: 450))
 p.addLine(to: CGPoint(x: 399, y: 441))
 p.addLine(to: CGPoint(x: 405, y: 438))
 p.addLine(to: CGPoint(x: 406, y: 436))
 p.addLine(to: CGPoint(x: 410, y: 435))
 p.addLine(to: CGPoint(x: 414, y: 431))
 p.addLine(to: CGPoint(x: 416, y: 431))
 p.addLine(to: CGPoint(x: 421, y: 425))
 p.addLine(to: CGPoint(x: 423, y: 425))
 p.addLine(to: CGPoint(x: 425, y: 421))
 p.addLine(to: CGPoint(x: 431, y: 416))
 p.addLine(to: CGPoint(x: 436, y: 406))
 p.addLine(to: CGPoint(x: 438, y: 405))
 p.addLine(to: CGPoint(x: 448, y: 378))
 p.addLine(to: CGPoint(x: 453, y: 344))
 p.addLine(to: CGPoint(x: 453, y: 303))
 p.addLine(to: CGPoint(x: 449, y: 301))
 p.addLine(to: CGPoint(x: 444, y: 295))
 p.addLine(to: CGPoint(x: 442, y: 295))
 p.addLine(to: CGPoint(x: 437, y: 289))
 p.addLine(to: CGPoint(x: 435, y: 289))
 p.addLine(to: CGPoint(x: 421, y: 276))
 p.addLine(to: CGPoint(x: 410, y: 272))
 p.closeSubpath()
 case "Image1":
 p.move(to: CGPoint(x: 280, y: 43))
 p.addLine(to: CGPoint(x: 344, y: 43))
 p.addCurve(to: CGPoint(x: 469, y: 168), control1: CGPoint(x: 413, y: 43), control2: CGPoint(x: 469, y: 99))
 p.addLine(to: CGPoint(x: 469, y: 213))
 case "File0":
 p.move(to: CGPoint(x: 133, y: 16))
 p.addLine(to: CGPoint(x: 349, y: 16))
 p.addLine(to: CGPoint(x: 359, y: 18))
 p.addLine(to: CGPoint(x: 375, y: 25))
 p.addLine(to: CGPoint(x: 380, y: 30))
 p.addLine(to: CGPoint(x: 382, y: 30))
 p.addLine(to: CGPoint(x: 421, y: 68))
 p.addLine(to: CGPoint(x: 423, y: 68))
 p.addLine(to: CGPoint(x: 435, y: 81))
 p.addLine(to: CGPoint(x: 437, y: 81))
 p.addLine(to: CGPoint(x: 450, y: 95))
 p.addLine(to: CGPoint(x: 452, y: 95))
 p.addLine(to: CGPoint(x: 465, y: 109))
 p.addLine(to: CGPoint(x: 467, y: 109))
 p.addLine(to: CGPoint(x: 485, y: 128))
 p.addLine(to: CGPoint(x: 492, y: 141))
 p.addLine(to: CGPoint(x: 496, y: 157))
 p.addLine(to: CGPoint(x: 495, y: 388))
 p.addLine(to: CGPoint(x: 488, y: 414))
 p.addLine(to: CGPoint(x: 479, y: 433))
 p.addLine(to: CGPoint(x: 475, y: 437))
 p.addLine(to: CGPoint(x: 471, y: 445))
 p.addLine(to: CGPoint(x: 467, y: 448))
 p.addLine(to: CGPoint(x: 467, y: 450))
 p.addLine(to: CGPoint(x: 459, y: 457))
 p.addLine(to: CGPoint(x: 459, y: 459))
 p.addLine(to: CGPoint(x: 457, y: 459))
 p.addLine(to: CGPoint(x: 449, y: 468))
 p.addLine(to: CGPoint(x: 447, y: 468))
 p.addLine(to: CGPoint(x: 441, y: 474))
 p.addLine(to: CGPoint(x: 414, y: 488))
 p.addLine(to: CGPoint(x: 398, y: 493))
 p.addLine(to: CGPoint(x: 379, y: 496))
 p.addLine(to: CGPoint(x: 133, y: 496))
 p.addLine(to: CGPoint(x: 110, y: 492))
 p.addLine(to: CGPoint(x: 93, y: 486))
 p.addLine(to: CGPoint(x: 79, y: 479))
 p.addLine(to: CGPoint(x: 75, y: 475))
 p.addLine(to: CGPoint(x: 67, y: 471))
 p.addLine(to: CGPoint(x: 64, y: 467))
 p.addLine(to: CGPoint(x: 62, y: 467))
 p.addLine(to: CGPoint(x: 55, y: 459))
 p.addLine(to: CGPoint(x: 53, y: 459))
 p.addLine(to: CGPoint(x: 53, y: 457))
 p.addLine(to: CGPoint(x: 41, y: 445))
 p.addLine(to: CGPoint(x: 39, y: 440))
 p.addLine(to: CGPoint(x: 33, y: 433))
 p.addLine(to: CGPoint(x: 24, y: 414))
 p.addLine(to: CGPoint(x: 19, y: 398))
 p.addLine(to: CGPoint(x: 16, y: 379))
 p.addLine(to: CGPoint(x: 16, y: 133))
 p.addLine(to: CGPoint(x: 19, y: 114))
 p.addLine(to: CGPoint(x: 26, y: 93))
 p.addLine(to: CGPoint(x: 33, y: 79))
 p.addLine(to: CGPoint(x: 37, y: 75))
 p.addLine(to: CGPoint(x: 41, y: 67))
 p.addLine(to: CGPoint(x: 44, y: 65))
 p.addLine(to: CGPoint(x: 44, y: 63))
 p.addLine(to: CGPoint(x: 62, y: 45))
 p.addLine(to: CGPoint(x: 64, y: 45))
 p.addLine(to: CGPoint(x: 67, y: 41))
 p.addLine(to: CGPoint(x: 72, y: 39))
 p.addLine(to: CGPoint(x: 79, y: 33))
 p.addLine(to: CGPoint(x: 93, y: 26))
 p.addLine(to: CGPoint(x: 110, y: 20))
 p.closeSubpath()
 p.move(to: CGPoint(x: 135, y: 48))
 p.addLine(to: CGPoint(x: 109, y: 54))
 p.addLine(to: CGPoint(x: 105, y: 57))
 p.addLine(to: CGPoint(x: 98, y: 59))
 p.addLine(to: CGPoint(x: 97, y: 61))
 p.addLine(to: CGPoint(x: 87, y: 66))
 p.addLine(to: CGPoint(x: 85, y: 69))
 p.addLine(to: CGPoint(x: 83, y: 69))
 p.addLine(to: CGPoint(x: 69, y: 83))
 p.addLine(to: CGPoint(x: 69, y: 85))
 p.addLine(to: CGPoint(x: 66, y: 87))
 p.addLine(to: CGPoint(x: 61, y: 97))
 p.addLine(to: CGPoint(x: 59, y: 98))
 p.addLine(to: CGPoint(x: 54, y: 109))
 p.addLine(to: CGPoint(x: 49, y: 127))
 p.addLine(to: CGPoint(x: 48, y: 378))
 p.addLine(to: CGPoint(x: 54, y: 403))
 p.addLine(to: CGPoint(x: 66, y: 425))
 p.addLine(to: CGPoint(x: 83, y: 443))
 p.addLine(to: CGPoint(x: 85, y: 443))
 p.addLine(to: CGPoint(x: 87, y: 446))
 p.addLine(to: CGPoint(x: 97, y: 451))
 p.addLine(to: CGPoint(x: 98, y: 453))
 p.addLine(to: CGPoint(x: 118, y: 461))
 p.addLine(to: CGPoint(x: 134, y: 464))
 p.addLine(to: CGPoint(x: 378, y: 464))
 p.addLine(to: CGPoint(x: 403, y: 458))
 p.addLine(to: CGPoint(x: 425, y: 446))
 p.addLine(to: CGPoint(x: 443, y: 429))
 p.addLine(to: CGPoint(x: 443, y: 427))
 p.addLine(to: CGPoint(x: 446, y: 425))
 p.addLine(to: CGPoint(x: 451, y: 415))
 p.addLine(to: CGPoint(x: 453, y: 414))
 p.addLine(to: CGPoint(x: 461, y: 394))
 p.addLine(to: CGPoint(x: 464, y: 378))
 p.addLine(to: CGPoint(x: 464, y: 160))
 p.addLine(to: CGPoint(x: 392, y: 160))
 p.addLine(to: CGPoint(x: 374, y: 155))
 p.addLine(to: CGPoint(x: 368, y: 152))
 p.addLine(to: CGPoint(x: 367, y: 150))
 p.addLine(to: CGPoint(x: 363, y: 149))
 p.addLine(to: CGPoint(x: 361, y: 146))
 p.addLine(to: CGPoint(x: 359, y: 146))
 p.addLine(to: CGPoint(x: 345, y: 130))
 p.addLine(to: CGPoint(x: 337, y: 110))
 p.addLine(to: CGPoint(x: 336, y: 48))
 p.closeSubpath()
 p.move(to: CGPoint(x: 369, y: 62))
 p.addLine(to: CGPoint(x: 368, y: 101))
 p.addLine(to: CGPoint(x: 371, y: 111))
 p.addLine(to: CGPoint(x: 379, y: 121))
 p.addLine(to: CGPoint(x: 390, y: 127))
 p.addLine(to: CGPoint(x: 395, y: 128))
 p.addLine(to: CGPoint(x: 439, y: 128))
 p.closeSubpath()
 case "Folder0":
 p.move(to: CGPoint(x: 256, y: 80))
 p.addLine(to: CGPoint(x: 368, y: 80))
 p.addQuadCurve(to: CGPoint(x: 480, y: 192), control: CGPoint(x: 480, y: 80))
 p.addLine(to: CGPoint(x: 480, y: 240))
 case "Folder1":
 p.move(to: CGPoint(x: 144, y: 32))
 p.addLine(to: CGPoint(x: 208, y: 32))
 p.addQuadCurve(to: CGPoint(x: 232, y: 48), control: CGPoint(x: 224, y: 32))
 p.addLine(to: CGPoint(x: 272, y: 112))
 p.addQuadCurve(to: CGPoint(x: 296, y: 128), control: CGPoint(x: 280, y: 128))
 p.addLine(to: CGPoint(x: 368, y: 128))
 p.addQuadCurve(to: CGPoint(x: 480, y: 240), control: CGPoint(x: 480, y: 128))
 p.addLine(to: CGPoint(x: 480, y: 368))
 p.addQuadCurve(to: CGPoint(x: 368, y: 480), control: CGPoint(x: 480, y: 480))
 p.addLine(to: CGPoint(x: 144, y: 480))
 p.addQuadCurve(to: CGPoint(x: 32, y: 368), control: CGPoint(x: 32, y: 480))
 p.addLine(to: CGPoint(x: 32, y: 144))
 p.addQuadCurve(to: CGPoint(x: 144, y: 32), control: CGPoint(x: 32, y: 32))
 p.closeSubpath()
 case "ImageAdd0":
 p.move(to: CGPoint(x: 168, y: 27))
 p.addLine(to: CGPoint(x: 282, y: 27))
 p.addLine(to: CGPoint(x: 288, y: 30))
 p.addLine(to: CGPoint(x: 292, y: 35))
 p.addLine(to: CGPoint(x: 293, y: 48))
 p.addLine(to: CGPoint(x: 287, y: 56))
 p.addLine(to: CGPoint(x: 280, y: 59))
 p.addLine(to: CGPoint(x: 168, y: 59))
 p.addLine(to: CGPoint(x: 134, y: 64))
 p.addLine(to: CGPoint(x: 113, y: 71))
 p.addLine(to: CGPoint(x: 107, y: 74))
 p.addLine(to: CGPoint(x: 106, y: 76))
 p.addLine(to: CGPoint(x: 102, y: 77))
 p.addLine(to: CGPoint(x: 98, y: 81))
 p.addLine(to: CGPoint(x: 96, y: 81))
 p.addLine(to: CGPoint(x: 91, y: 87))
 p.addLine(to: CGPoint(x: 89, y: 87))
 p.addLine(to: CGPoint(x: 86, y: 90))
 p.addLine(to: CGPoint(x: 86, y: 92))
 p.addLine(to: CGPoint(x: 81, y: 96))
 p.addLine(to: CGPoint(x: 81, y: 98))
 p.addLine(to: CGPoint(x: 77, y: 102))
 p.addLine(to: CGPoint(x: 76, y: 106))
 p.addLine(to: CGPoint(x: 74, y: 107))
 p.addLine(to: CGPoint(x: 71, y: 113))
 p.addLine(to: CGPoint(x: 65, y: 130))
 p.addLine(to: CGPoint(x: 59, y: 168))
 p.addLine(to: CGPoint(x: 59, y: 345))
 p.addLine(to: CGPoint(x: 65, y: 379))
 p.addLine(to: CGPoint(x: 67, y: 379))
 p.addLine(to: CGPoint(x: 77, y: 371))
 p.addLine(to: CGPoint(x: 82, y: 369))
 p.addLine(to: CGPoint(x: 83, y: 367))
 p.addLine(to: CGPoint(x: 85, y: 367))
 p.addLine(to: CGPoint(x: 87, y: 364))
 p.addLine(to: CGPoint(x: 91, y: 363))
 p.addLine(to: CGPoint(x: 93, y: 360))
 p.addLine(to: CGPoint(x: 95, y: 360))
 p.addLine(to: CGPoint(x: 108, y: 350))
 p.addLine(to: CGPoint(x: 110, y: 350))
 p.addLine(to: CGPoint(x: 120, y: 342))
 p.addLine(to: CGPoint(x: 125, y: 340))
 p.addLine(to: CGPoint(x: 126, y: 338))
 p.addLine(to: CGPoint(x: 128, y: 338))
 p.addLine(to: CGPoint(x: 132, y: 334))
 p.addLine(to: CGPoint(x: 134, y: 334))
 p.addLine(to: CGPoint(x: 147, y: 324))
 p.addLine(to: CGPoint(x: 155, y: 320))
 p.addLine(to: CGPoint(x: 156, y: 318))
 p.addLine(to: CGPoint(x: 174, y: 311))
 p.addLine(to: CGPoint(x: 196, y: 310))
 p.addLine(to: CGPoint(x: 206, y: 312))
 p.addLine(to: CGPoint(x: 222, y: 319))
 p.addLine(to: CGPoint(x: 227, y: 324))
 p.addLine(to: CGPoint(x: 229, y: 324))
 p.addLine(to: CGPoint(x: 234, y: 330))
 p.addLine(to: CGPoint(x: 236, y: 330))
 p.addLine(to: CGPoint(x: 238, y: 333))
 p.addLine(to: CGPoint(x: 244, y: 336))
 p.addLine(to: CGPoint(x: 255, y: 338))
 p.addLine(to: CGPoint(x: 267, y: 336))
 p.addLine(to: CGPoint(x: 273, y: 333))
 p.addLine(to: CGPoint(x: 275, y: 330))
 p.addLine(to: CGPoint(x: 277, y: 330))
 p.addLine(to: CGPoint(x: 282, y: 324))
 p.addLine(to: CGPoint(x: 284, y: 324))
 p.addLine(to: CGPoint(x: 289, y: 318))
 p.addLine(to: CGPoint(x: 291, y: 318))
 p.addLine(to: CGPoint(x: 296, y: 312))
 p.addLine(to: CGPoint(x: 298, y: 312))
 p.addLine(to: CGPoint(x: 303, y: 306))
 p.addLine(to: CGPoint(x: 305, y: 306))
 p.addLine(to: CGPoint(x: 317, y: 294))
 p.addLine(to: CGPoint(x: 319, y: 294))
 p.addLine(to: CGPoint(x: 324, y: 288))
 p.addLine(to: CGPoint(x: 326, y: 288))
 p.addLine(to: CGPoint(x: 345, y: 270))
 p.addLine(to: CGPoint(x: 347, y: 270))
 p.addLine(to: CGPoint(x: 360, y: 257))
 p.addLine(to: CGPoint(x: 362, y: 257))
 p.addLine(to: CGPoint(x: 369, y: 250))
 p.addLine(to: CGPoint(x: 383, y: 243))
 p.addLine(to: CGPoint(x: 396, y: 240))
 p.addLine(to: CGPoint(x: 419, y: 241))
 p.addLine(to: CGPoint(x: 435, y: 247))
 p.addLine(to: CGPoint(x: 453, y: 261))
 p.addLine(to: CGPoint(x: 454, y: 207))
 p.addLine(to: CGPoint(x: 461, y: 199))
 p.addLine(to: CGPoint(x: 472, y: 197))
 p.addLine(to: CGPoint(x: 479, y: 200))
 p.addLine(to: CGPoint(x: 485, y: 208))
 p.addLine(to: CGPoint(x: 485, y: 344))
 p.addLine(to: CGPoint(x: 481, y: 376))
 p.addLine(to: CGPoint(x: 474, y: 402))
 p.addLine(to: CGPoint(x: 462, y: 427))
 p.addLine(to: CGPoint(x: 443, y: 450))
 p.addLine(to: CGPoint(x: 441, y: 450))
 p.addLine(to: CGPoint(x: 437, y: 455))
 p.addLine(to: CGPoint(x: 435, y: 455))
 p.addLine(to: CGPoint(x: 433, y: 458))
 p.addLine(to: CGPoint(x: 423, y: 463))
 p.addLine(to: CGPoint(x: 422, y: 465))
 p.addLine(to: CGPoint(x: 407, y: 472))
 p.addLine(to: CGPoint(x: 404, y: 472))
 p.addLine(to: CGPoint(x: 402, y: 474))
 p.addLine(to: CGPoint(x: 392, y: 476))
 p.addLine(to: CGPoint(x: 389, y: 478))
 p.addLine(to: CGPoint(x: 364, y: 483))
 p.addLine(to: CGPoint(x: 344, y: 485))
 p.addLine(to: CGPoint(x: 157, y: 484))
 p.addLine(to: CGPoint(x: 123, y: 478))
 p.addLine(to: CGPoint(x: 92, y: 466))
 p.addLine(to: CGPoint(x: 91, y: 464))
 p.addLine(to: CGPoint(x: 85, y: 462))
 p.addLine(to: CGPoint(x: 77, y: 455))
 p.addLine(to: CGPoint(x: 75, y: 455))
 p.addLine(to: CGPoint(x: 71, y: 450))
 p.addLine(to: CGPoint(x: 69, y: 450))
 p.addLine(to: CGPoint(x: 57, y: 437))
 p.addLine(to: CGPoint(x: 57, y: 435))
 p.addLine(to: CGPoint(x: 54, y: 433))
 p.addLine(to: CGPoint(x: 49, y: 423))
 p.addLine(to: CGPoint(x: 47, y: 422))
 p.addLine(to: CGPoint(x: 40, y: 407))
 p.addLine(to: CGPoint(x: 40, y: 404))
 p.addLine(to: CGPoint(x: 38, y: 402))
 p.addLine(to: CGPoint(x: 36, y: 392))
 p.addLine(to: CGPoint(x: 34, y: 389))
 p.addLine(to: CGPoint(x: 29, y: 364))
 p.addLine(to: CGPoint(x: 27, y: 344))
 p.addLine(to: CGPoint(x: 27, y: 168))
 p.addLine(to: CGPoint(x: 31, y: 136))
 p.addLine(to: CGPoint(x: 36, y: 116))
 p.addLine(to: CGPoint(x: 42, y: 103))
 p.addLine(to: CGPoint(x: 42, y: 100))
 p.addLine(to: CGPoint(x: 54, y: 79))
 p.addLine(to: CGPoint(x: 62, y: 71))
 p.addLine(to: CGPoint(x: 62, y: 69))
 p.addLine(to: CGPoint(x: 79, y: 54))
 p.addLine(to: CGPoint(x: 100, y: 42))
 p.addLine(to: CGPoint(x: 103, y: 42))
 p.addLine(to: CGPoint(x: 116, y: 36))
 p.addLine(to: CGPoint(x: 136, y: 31))
 p.closeSubpath()
 p.move(to: CGPoint(x: 391, y: 32))
 p.addLine(to: CGPoint(x: 399, y: 32))
 p.addLine(to: CGPoint(x: 405, y: 35))
 p.addLine(to: CGPoint(x: 410, y: 42))
 p.addLine(to: CGPoint(x: 411, y: 91))
 p.addLine(to: CGPoint(x: 458, y: 91))
 p.addLine(to: CGPoint(x: 464, y: 94))
 p.addLine(to: CGPoint(x: 469, y: 102))
 p.addLine(to: CGPoint(x: 469, y: 112))
 p.addLine(to: CGPoint(x: 467, y: 116))
 p.addLine(to: CGPoint(x: 459, y: 122))
 p.addLine(to: CGPoint(x: 411, y: 123))
 p.addLine(to: CGPoint(x: 411, y: 168))
 p.addLine(to: CGPoint(x: 408, y: 175))
 p.addLine(to: CGPoint(x: 400, y: 181))
 p.addLine(to: CGPoint(x: 387, y: 180))
 p.addLine(to: CGPoint(x: 380, y: 173))
 p.addLine(to: CGPoint(x: 379, y: 123))
 p.addLine(to: CGPoint(x: 334, y: 123))
 p.addLine(to: CGPoint(x: 325, y: 119))
 p.addLine(to: CGPoint(x: 320, y: 111))
 p.addLine(to: CGPoint(x: 320, y: 103))
 p.addLine(to: CGPoint(x: 322, y: 98))
 p.addLine(to: CGPoint(x: 331, y: 91))
 p.addLine(to: CGPoint(x: 379, y: 90))
 p.addLine(to: CGPoint(x: 379, y: 43))
 p.addLine(to: CGPoint(x: 386, y: 34))
 p.closeSubpath()
 p.move(to: CGPoint(x: 184, y: 112))
 p.addLine(to: CGPoint(x: 199, y: 112))
 p.addLine(to: CGPoint(x: 209, y: 114))
 p.addLine(to: CGPoint(x: 227, y: 123))
 p.addLine(to: CGPoint(x: 237, y: 132))
 p.addLine(to: CGPoint(x: 237, y: 134))
 p.addLine(to: CGPoint(x: 242, y: 139))
 p.addLine(to: CGPoint(x: 250, y: 159))
 p.addLine(to: CGPoint(x: 250, y: 182))
 p.addLine(to: CGPoint(x: 246, y: 195))
 p.addLine(to: CGPoint(x: 242, y: 200))
 p.addLine(to: CGPoint(x: 241, y: 204))
 p.addLine(to: CGPoint(x: 229, y: 217))
 p.addLine(to: CGPoint(x: 224, y: 219))
 p.addLine(to: CGPoint(x: 223, y: 221))
 p.addLine(to: CGPoint(x: 213, y: 226))
 p.addLine(to: CGPoint(x: 202, y: 229))
 p.addLine(to: CGPoint(x: 182, y: 229))
 p.addLine(to: CGPoint(x: 174, y: 227))
 p.addLine(to: CGPoint(x: 155, y: 217))
 p.addLine(to: CGPoint(x: 143, y: 204))
 p.addLine(to: CGPoint(x: 142, y: 200))
 p.addLine(to: CGPoint(x: 138, y: 195))
 p.addLine(to: CGPoint(x: 134, y: 182))
 p.addLine(to: CGPoint(x: 134, y: 159))
 p.addLine(to: CGPoint(x: 137, y: 149))
 p.addLine(to: CGPoint(x: 144, y: 136))
 p.addLine(to: CGPoint(x: 152, y: 127))
 p.addLine(to: CGPoint(x: 154, y: 127))
 p.addLine(to: CGPoint(x: 163, y: 119))
 p.closeSubpath()
 p.move(to: CGPoint(x: 188, y: 144))
 p.addLine(to: CGPoint(x: 177, y: 148))
 p.addLine(to: CGPoint(x: 169, y: 156))
 p.addLine(to: CGPoint(x: 165, y: 168))
 p.addLine(to: CGPoint(x: 166, y: 178))
 p.addLine(to: CGPoint(x: 171, y: 188))
 p.addLine(to: CGPoint(x: 178, y: 194))
 p.addLine(to: CGPoint(x: 186, y: 197))
 p.addLine(to: CGPoint(x: 199, y: 197))
 p.addLine(to: CGPoint(x: 209, y: 192))
 p.addLine(to: CGPoint(x: 215, y: 185))
 p.addLine(to: CGPoint(x: 219, y: 173))
 p.addLine(to: CGPoint(x: 218, y: 163))
 p.addLine(to: CGPoint(x: 215, y: 156))
 p.addLine(to: CGPoint(x: 207, y: 148))
 p.addLine(to: CGPoint(x: 197, y: 144))
 p.closeSubpath()
 p.move(to: CGPoint(x: 400, y: 272))
 p.addLine(to: CGPoint(x: 392, y: 274))
 p.addLine(to: CGPoint(x: 385, y: 278))
 p.addLine(to: CGPoint(x: 367, y: 295))
 p.addLine(to: CGPoint(x: 365, y: 295))
 p.addLine(to: CGPoint(x: 360, y: 301))
 p.addLine(to: CGPoint(x: 358, y: 301))
 p.addLine(to: CGPoint(x: 352, y: 308))
 p.addLine(to: CGPoint(x: 350, y: 308))
 p.addLine(to: CGPoint(x: 346, y: 313))
 p.addLine(to: CGPoint(x: 344, y: 313))
 p.addLine(to: CGPoint(x: 331, y: 326))
 p.addLine(to: CGPoint(x: 329, y: 326))
 p.addLine(to: CGPoint(x: 324, y: 332))
 p.addLine(to: CGPoint(x: 322, y: 332))
 p.addLine(to: CGPoint(x: 311, y: 343))
 p.addLine(to: CGPoint(x: 309, y: 343))
 p.addLine(to: CGPoint(x: 303, y: 350))
 p.addLine(to: CGPoint(x: 301, y: 350))
 p.addLine(to: CGPoint(x: 297, y: 355))
 p.addLine(to: CGPoint(x: 295, y: 355))
 p.addLine(to: CGPoint(x: 293, y: 358))
 p.addLine(to: CGPoint(x: 291, y: 358))
 p.addLine(to: CGPoint(x: 283, y: 364))
 p.addLine(to: CGPoint(x: 280, y: 364))
 p.addLine(to: CGPoint(x: 272, y: 368))
 p.addLine(to: CGPoint(x: 259, y: 370))
 p.addLine(to: CGPoint(x: 239, y: 368))
 p.addLine(to: CGPoint(x: 224, y: 362))
 p.addLine(to: CGPoint(x: 203, y: 345))
 p.addLine(to: CGPoint(x: 193, y: 342))
 p.addLine(to: CGPoint(x: 183, y: 342))
 p.addLine(to: CGPoint(x: 170, y: 347))
 p.addLine(to: CGPoint(x: 166, y: 351))
 p.addLine(to: CGPoint(x: 164, y: 351))
 p.addLine(to: CGPoint(x: 154, y: 359))
 p.addLine(to: CGPoint(x: 149, y: 361))
 p.addLine(to: CGPoint(x: 148, y: 363))
 p.addLine(to: CGPoint(x: 146, y: 363))
 p.addLine(to: CGPoint(x: 144, y: 366))
 p.addLine(to: CGPoint(x: 142, y: 366))
 p.addLine(to: CGPoint(x: 141, y: 368))
 p.addLine(to: CGPoint(x: 136, y: 370))
 p.addLine(to: CGPoint(x: 126, y: 378))
 p.addLine(to: CGPoint(x: 121, y: 380))
 p.addLine(to: CGPoint(x: 120, y: 382))
 p.addLine(to: CGPoint(x: 118, y: 382))
 p.addLine(to: CGPoint(x: 108, y: 390))
 p.addLine(to: CGPoint(x: 103, y: 392))
 p.addLine(to: CGPoint(x: 102, y: 394))
 p.addLine(to: CGPoint(x: 100, y: 394))
 p.addLine(to: CGPoint(x: 99, y: 396))
 p.addLine(to: CGPoint(x: 94, y: 398))
 p.addLine(to: CGPoint(x: 93, y: 400))
 p.addLine(to: CGPoint(x: 79, y: 408))
 p.addLine(to: CGPoint(x: 78, y: 411))
 p.addLine(to: CGPoint(x: 82, y: 415))
 p.addLine(to: CGPoint(x: 82, y: 417))
 p.addLine(to: CGPoint(x: 95, y: 430))
 p.addLine(to: CGPoint(x: 103, y: 434))
 p.addLine(to: CGPoint(x: 104, y: 436))
 p.addLine(to: CGPoint(x: 127, y: 446))
 p.addLine(to: CGPoint(x: 157, y: 452))
 p.addLine(to: CGPoint(x: 344, y: 453))
 p.addLine(to: CGPoint(x: 369, y: 450))
 p.addLine(to: CGPoint(x: 399, y: 441))
 p.addLine(to: CGPoint(x: 405, y: 438))
 p.addLine(to: CGPoint(x: 406, y: 436))
 p.addLine(to: CGPoint(x: 410, y: 435))
 p.addLine(to: CGPoint(x: 414, y: 431))
 p.addLine(to: CGPoint(x: 416, y: 431))
 p.addLine(to: CGPoint(x: 421, y: 425))
 p.addLine(to: CGPoint(x: 423, y: 425))
 p.addLine(to: CGPoint(x: 425, y: 421))
 p.addLine(to: CGPoint(x: 431, y: 416))
 p.addLine(to: CGPoint(x: 436, y: 406))
 p.addLine(to: CGPoint(x: 438, y: 405))
 p.addLine(to: CGPoint(x: 448, y: 378))
 p.addLine(to: CGPoint(x: 453, y: 344))
 p.addLine(to: CGPoint(x: 453, y: 303))
 p.addLine(to: CGPoint(x: 449, y: 301))
 p.addLine(to: CGPoint(x: 444, y: 295))
 p.addLine(to: CGPoint(x: 442, y: 295))
 p.addLine(to: CGPoint(x: 437, y: 289))
 p.addLine(to: CGPoint(x: 435, y: 289))
 p.addLine(to: CGPoint(x: 421, y: 276))
 p.addLine(to: CGPoint(x: 410, y: 272))
 p.closeSubpath()
 case "FileAdd0":
 p.move(to: CGPoint(x: 133, y: 16))
 p.addLine(to: CGPoint(x: 349, y: 16))
 p.addLine(to: CGPoint(x: 359, y: 18))
 p.addLine(to: CGPoint(x: 375, y: 25))
 p.addLine(to: CGPoint(x: 380, y: 30))
 p.addLine(to: CGPoint(x: 382, y: 30))
 p.addLine(to: CGPoint(x: 421, y: 68))
 p.addLine(to: CGPoint(x: 423, y: 68))
 p.addLine(to: CGPoint(x: 435, y: 81))
 p.addLine(to: CGPoint(x: 437, y: 81))
 p.addLine(to: CGPoint(x: 450, y: 95))
 p.addLine(to: CGPoint(x: 452, y: 95))
 p.addLine(to: CGPoint(x: 465, y: 109))
 p.addLine(to: CGPoint(x: 467, y: 109))
 p.addLine(to: CGPoint(x: 485, y: 128))
 p.addLine(to: CGPoint(x: 492, y: 141))
 p.addLine(to: CGPoint(x: 496, y: 157))
 p.addLine(to: CGPoint(x: 495, y: 388))
 p.addLine(to: CGPoint(x: 488, y: 414))
 p.addLine(to: CGPoint(x: 479, y: 433))
 p.addLine(to: CGPoint(x: 475, y: 437))
 p.addLine(to: CGPoint(x: 471, y: 445))
 p.addLine(to: CGPoint(x: 467, y: 448))
 p.addLine(to: CGPoint(x: 467, y: 450))
 p.addLine(to: CGPoint(x: 459, y: 457))
 p.addLine(to: CGPoint(x: 459, y: 459))
 p.addLine(to: CGPoint(x: 457, y: 459))
 p.addLine(to: CGPoint(x: 449, y: 468))
 p.addLine(to: CGPoint(x: 447, y: 468))
 p.addLine(to: CGPoint(x: 441, y: 474))
 p.addLine(to: CGPoint(x: 414, y: 488))
 p.addLine(to: CGPoint(x: 398, y: 493))
 p.addLine(to: CGPoint(x: 379, y: 496))
 p.addLine(to: CGPoint(x: 133, y: 496))
 p.addLine(to: CGPoint(x: 110, y: 492))
 p.addLine(to: CGPoint(x: 93, y: 486))
 p.addLine(to: CGPoint(x: 79, y: 479))
 p.addLine(to: CGPoint(x: 75, y: 475))
 p.addLine(to: CGPoint(x: 67, y: 471))
 p.addLine(to: CGPoint(x: 64, y: 467))
 p.addLine(to: CGPoint(x: 62, y: 467))
 p.addLine(to: CGPoint(x: 55, y: 459))
 p.addLine(to: CGPoint(x: 53, y: 459))
 p.addLine(to: CGPoint(x: 53, y: 457))
 p.addLine(to: CGPoint(x: 41, y: 445))
 p.addLine(to: CGPoint(x: 39, y: 440))
 p.addLine(to: CGPoint(x: 33, y: 433))
 p.addLine(to: CGPoint(x: 24, y: 414))
 p.addLine(to: CGPoint(x: 19, y: 398))
 p.addLine(to: CGPoint(x: 16, y: 379))
 p.addLine(to: CGPoint(x: 16, y: 133))
 p.addLine(to: CGPoint(x: 19, y: 114))
 p.addLine(to: CGPoint(x: 26, y: 93))
 p.addLine(to: CGPoint(x: 33, y: 79))
 p.addLine(to: CGPoint(x: 37, y: 75))
 p.addLine(to: CGPoint(x: 41, y: 67))
 p.addLine(to: CGPoint(x: 44, y: 65))
 p.addLine(to: CGPoint(x: 44, y: 63))
 p.addLine(to: CGPoint(x: 62, y: 45))
 p.addLine(to: CGPoint(x: 64, y: 45))
 p.addLine(to: CGPoint(x: 67, y: 41))
 p.addLine(to: CGPoint(x: 72, y: 39))
 p.addLine(to: CGPoint(x: 79, y: 33))
 p.addLine(to: CGPoint(x: 93, y: 26))
 p.addLine(to: CGPoint(x: 110, y: 20))
 p.closeSubpath()
 p.move(to: CGPoint(x: 135, y: 48))
 p.addLine(to: CGPoint(x: 109, y: 54))
 p.addLine(to: CGPoint(x: 105, y: 57))
 p.addLine(to: CGPoint(x: 98, y: 59))
 p.addLine(to: CGPoint(x: 97, y: 61))
 p.addLine(to: CGPoint(x: 87, y: 66))
 p.addLine(to: CGPoint(x: 85, y: 69))
 p.addLine(to: CGPoint(x: 83, y: 69))
 p.addLine(to: CGPoint(x: 69, y: 83))
 p.addLine(to: CGPoint(x: 69, y: 85))
 p.addLine(to: CGPoint(x: 66, y: 87))
 p.addLine(to: CGPoint(x: 61, y: 97))
 p.addLine(to: CGPoint(x: 59, y: 98))
 p.addLine(to: CGPoint(x: 54, y: 109))
 p.addLine(to: CGPoint(x: 49, y: 127))
 p.addLine(to: CGPoint(x: 48, y: 378))
 p.addLine(to: CGPoint(x: 54, y: 403))
 p.addLine(to: CGPoint(x: 66, y: 425))
 p.addLine(to: CGPoint(x: 83, y: 443))
 p.addLine(to: CGPoint(x: 85, y: 443))
 p.addLine(to: CGPoint(x: 87, y: 446))
 p.addLine(to: CGPoint(x: 97, y: 451))
 p.addLine(to: CGPoint(x: 98, y: 453))
 p.addLine(to: CGPoint(x: 118, y: 461))
 p.addLine(to: CGPoint(x: 134, y: 464))
 p.addLine(to: CGPoint(x: 378, y: 464))
 p.addLine(to: CGPoint(x: 403, y: 458))
 p.addLine(to: CGPoint(x: 425, y: 446))
 p.addLine(to: CGPoint(x: 443, y: 429))
 p.addLine(to: CGPoint(x: 443, y: 427))
 p.addLine(to: CGPoint(x: 446, y: 425))
 p.addLine(to: CGPoint(x: 451, y: 415))
 p.addLine(to: CGPoint(x: 453, y: 414))
 p.addLine(to: CGPoint(x: 461, y: 394))
 p.addLine(to: CGPoint(x: 464, y: 378))
 p.addLine(to: CGPoint(x: 464, y: 160))
 p.addLine(to: CGPoint(x: 392, y: 160))
 p.addLine(to: CGPoint(x: 374, y: 155))
 p.addLine(to: CGPoint(x: 368, y: 152))
 p.addLine(to: CGPoint(x: 367, y: 150))
 p.addLine(to: CGPoint(x: 363, y: 149))
 p.addLine(to: CGPoint(x: 361, y: 146))
 p.addLine(to: CGPoint(x: 359, y: 146))
 p.addLine(to: CGPoint(x: 345, y: 130))
 p.addLine(to: CGPoint(x: 337, y: 110))
 p.addLine(to: CGPoint(x: 336, y: 48))
 p.closeSubpath()
 p.move(to: CGPoint(x: 369, y: 62))
 p.addLine(to: CGPoint(x: 368, y: 101))
 p.addLine(to: CGPoint(x: 371, y: 111))
 p.addLine(to: CGPoint(x: 379, y: 121))
 p.addLine(to: CGPoint(x: 390, y: 127))
 p.addLine(to: CGPoint(x: 395, y: 128))
 p.addLine(to: CGPoint(x: 439, y: 128))
 p.closeSubpath()
 p.move(to: CGPoint(x: 252, y: 168))
 p.addLine(to: CGPoint(x: 260, y: 168))
 p.addLine(to: CGPoint(x: 265, y: 170))
 p.addLine(to: CGPoint(x: 270, y: 175))
 p.addLine(to: CGPoint(x: 272, y: 180))
 p.addLine(to: CGPoint(x: 272, y: 240))
 p.addLine(to: CGPoint(x: 332, y: 240))
 p.addLine(to: CGPoint(x: 337, y: 242))
 p.addLine(to: CGPoint(x: 342, y: 247))
 p.addLine(to: CGPoint(x: 344, y: 252))
 p.addLine(to: CGPoint(x: 344, y: 260))
 p.addLine(to: CGPoint(x: 342, y: 265))
 p.addLine(to: CGPoint(x: 337, y: 270))
 p.addLine(to: CGPoint(x: 332, y: 272))
 p.addLine(to: CGPoint(x: 272, y: 272))
 p.addLine(to: CGPoint(x: 272, y: 332))
 p.addLine(to: CGPoint(x: 270, y: 337))
 p.addLine(to: CGPoint(x: 265, y: 342))
 p.addLine(to: CGPoint(x: 260, y: 344))
 p.addLine(to: CGPoint(x: 252, y: 344))
 p.addLine(to: CGPoint(x: 247, y: 342))
 p.addLine(to: CGPoint(x: 242, y: 337))
 p.addLine(to: CGPoint(x: 240, y: 332))
 p.addLine(to: CGPoint(x: 240, y: 272))
 p.addLine(to: CGPoint(x: 180, y: 272))
 p.addLine(to: CGPoint(x: 175, y: 270))
 p.addLine(to: CGPoint(x: 170, y: 265))
 p.addLine(to: CGPoint(x: 168, y: 260))
 p.addLine(to: CGPoint(x: 168, y: 252))
 p.addLine(to: CGPoint(x: 170, y: 247))
 p.addLine(to: CGPoint(x: 175, y: 242))
 p.addLine(to: CGPoint(x: 180, y: 240))
 p.addLine(to: CGPoint(x: 240, y: 240))
 p.addLine(to: CGPoint(x: 240, y: 180))
 p.addLine(to: CGPoint(x: 242, y: 175))
 p.addLine(to: CGPoint(x: 247, y: 170))
 p.closeSubpath()
 case "FolderAdd0":
 p.move(to: CGPoint(x: 256, y: 80))
 p.addLine(to: CGPoint(x: 368, y: 80))
 p.addQuadCurve(to: CGPoint(x: 480, y: 192), control: CGPoint(x: 480, y: 80))
 p.addLine(to: CGPoint(x: 480, y: 240))
 case "FolderAdd1":
 p.move(to: CGPoint(x: 144, y: 32))
 p.addLine(to: CGPoint(x: 208, y: 32))
 p.addQuadCurve(to: CGPoint(x: 232, y: 48), control: CGPoint(x: 224, y: 32))
 p.addLine(to: CGPoint(x: 272, y: 112))
 p.addQuadCurve(to: CGPoint(x: 296, y: 128), control: CGPoint(x: 280, y: 128))
 p.addLine(to: CGPoint(x: 368, y: 128))
 p.addQuadCurve(to: CGPoint(x: 480, y: 240), control: CGPoint(x: 480, y: 128))
 p.addLine(to: CGPoint(x: 480, y: 368))
 p.addQuadCurve(to: CGPoint(x: 368, y: 480), control: CGPoint(x: 480, y: 480))
 p.addLine(to: CGPoint(x: 144, y: 480))
 p.addQuadCurve(to: CGPoint(x: 32, y: 368), control: CGPoint(x: 32, y: 480))
 p.addLine(to: CGPoint(x: 32, y: 144))
 p.addQuadCurve(to: CGPoint(x: 144, y: 32), control: CGPoint(x: 32, y: 32))
 p.closeSubpath()
 case "FolderAdd2":
 p.move(to: CGPoint(x: 252, y: 216))
 p.addLine(to: CGPoint(x: 260, y: 216))
 p.addLine(to: CGPoint(x: 265, y: 218))
 p.addLine(to: CGPoint(x: 270, y: 223))
 p.addLine(to: CGPoint(x: 272, y: 228))
 p.addLine(to: CGPoint(x: 272, y: 288))
 p.addLine(to: CGPoint(x: 332, y: 288))
 p.addLine(to: CGPoint(x: 337, y: 290))
 p.addLine(to: CGPoint(x: 342, y: 295))
 p.addLine(to: CGPoint(x: 344, y: 300))
 p.addLine(to: CGPoint(x: 344, y: 308))
 p.addLine(to: CGPoint(x: 342, y: 313))
 p.addLine(to: CGPoint(x: 337, y: 318))
 p.addLine(to: CGPoint(x: 332, y: 320))
 p.addLine(to: CGPoint(x: 272, y: 320))
 p.addLine(to: CGPoint(x: 272, y: 380))
 p.addLine(to: CGPoint(x: 270, y: 385))
 p.addLine(to: CGPoint(x: 265, y: 390))
 p.addLine(to: CGPoint(x: 260, y: 392))
 p.addLine(to: CGPoint(x: 252, y: 392))
 p.addLine(to: CGPoint(x: 247, y: 390))
 p.addLine(to: CGPoint(x: 242, y: 385))
 p.addLine(to: CGPoint(x: 240, y: 380))
 p.addLine(to: CGPoint(x: 240, y: 320))
 p.addLine(to: CGPoint(x: 180, y: 320))
 p.addLine(to: CGPoint(x: 175, y: 318))
 p.addLine(to: CGPoint(x: 170, y: 313))
 p.addLine(to: CGPoint(x: 168, y: 308))
 p.addLine(to: CGPoint(x: 168, y: 300))
 p.addLine(to: CGPoint(x: 170, y: 295))
 p.addLine(to: CGPoint(x: 175, y: 290))
 p.addLine(to: CGPoint(x: 180, y: 288))
 p.addLine(to: CGPoint(x: 240, y: 288))
 p.addLine(to: CGPoint(x: 240, y: 228))
 p.addLine(to: CGPoint(x: 242, y: 223))
 p.addLine(to: CGPoint(x: 247, y: 218))
 p.closeSubpath()
 case "AddContact0":
 p.move(to: CGPoint(x: 250, y: 21))
 p.addLine(to: CGPoint(x: 272, y: 22))
 p.addLine(to: CGPoint(x: 286, y: 25))
 p.addLine(to: CGPoint(x: 306, y: 33))
 p.addLine(to: CGPoint(x: 307, y: 35))
 p.addLine(to: CGPoint(x: 316, y: 39))
 p.addLine(to: CGPoint(x: 322, y: 45))
 p.addLine(to: CGPoint(x: 324, y: 45))
 p.addLine(to: CGPoint(x: 339, y: 60))
 p.addLine(to: CGPoint(x: 339, y: 62))
 p.addLine(to: CGPoint(x: 342, y: 64))
 p.addLine(to: CGPoint(x: 346, y: 72))
 p.addLine(to: CGPoint(x: 348, y: 73))
 p.addLine(to: CGPoint(x: 350, y: 79))
 p.addLine(to: CGPoint(x: 352, y: 80))
 p.addLine(to: CGPoint(x: 352, y: 83))
 p.addLine(to: CGPoint(x: 355, y: 87))
 p.addLine(to: CGPoint(x: 360, y: 102))
 p.addLine(to: CGPoint(x: 363, y: 122))
 p.addLine(to: CGPoint(x: 362, y: 144))
 p.addLine(to: CGPoint(x: 358, y: 161))
 p.addLine(to: CGPoint(x: 348, y: 183))
 p.addLine(to: CGPoint(x: 346, y: 184))
 p.addLine(to: CGPoint(x: 342, y: 192))
 p.addLine(to: CGPoint(x: 339, y: 194))
 p.addLine(to: CGPoint(x: 339, y: 196))
 p.addLine(to: CGPoint(x: 324, y: 211))
 p.addLine(to: CGPoint(x: 322, y: 211))
 p.addLine(to: CGPoint(x: 320, y: 214))
 p.addLine(to: CGPoint(x: 312, y: 218))
 p.addLine(to: CGPoint(x: 311, y: 220))
 p.addLine(to: CGPoint(x: 307, y: 221))
 p.addLine(to: CGPoint(x: 306, y: 223))
 p.addLine(to: CGPoint(x: 286, y: 231))
 p.addLine(to: CGPoint(x: 262, y: 235))
 p.addLine(to: CGPoint(x: 240, y: 234))
 p.addLine(to: CGPoint(x: 223, y: 230))
 p.addLine(to: CGPoint(x: 201, y: 220))
 p.addLine(to: CGPoint(x: 200, y: 218))
 p.addLine(to: CGPoint(x: 192, y: 214))
 p.addLine(to: CGPoint(x: 190, y: 211))
 p.addLine(to: CGPoint(x: 188, y: 211))
 p.addLine(to: CGPoint(x: 173, y: 196))
 p.addLine(to: CGPoint(x: 173, y: 194))
 p.addLine(to: CGPoint(x: 170, y: 192))
 p.addLine(to: CGPoint(x: 166, y: 184))
 p.addLine(to: CGPoint(x: 164, y: 183))
 p.addLine(to: CGPoint(x: 162, y: 177))
 p.addLine(to: CGPoint(x: 160, y: 176))
 p.addLine(to: CGPoint(x: 160, y: 173))
 p.addLine(to: CGPoint(x: 157, y: 169))
 p.addLine(to: CGPoint(x: 157, y: 166))
 p.addLine(to: CGPoint(x: 153, y: 158))
 p.addLine(to: CGPoint(x: 149, y: 134))
 p.addLine(to: CGPoint(x: 150, y: 112))
 p.addLine(to: CGPoint(x: 153, y: 98))
 p.addLine(to: CGPoint(x: 157, y: 90))
 p.addLine(to: CGPoint(x: 157, y: 87))
 p.addLine(to: CGPoint(x: 160, y: 83))
 p.addLine(to: CGPoint(x: 160, y: 80))
 p.addLine(to: CGPoint(x: 162, y: 79))
 p.addLine(to: CGPoint(x: 164, y: 73))
 p.addLine(to: CGPoint(x: 166, y: 72))
 p.addLine(to: CGPoint(x: 170, y: 64))
 p.addLine(to: CGPoint(x: 173, y: 62))
 p.addLine(to: CGPoint(x: 173, y: 60))
 p.addLine(to: CGPoint(x: 188, y: 45))
 p.addLine(to: CGPoint(x: 190, y: 45))
 p.addLine(to: CGPoint(x: 192, y: 42))
 p.addLine(to: CGPoint(x: 200, y: 38))
 p.addLine(to: CGPoint(x: 201, y: 36))
 p.addLine(to: CGPoint(x: 223, y: 26))
 p.closeSubpath()
 p.move(to: CGPoint(x: 249, y: 64))
 p.addLine(to: CGPoint(x: 238, y: 66))
 p.addLine(to: CGPoint(x: 222, y: 73))
 p.addLine(to: CGPoint(x: 206, y: 87))
 p.addLine(to: CGPoint(x: 206, y: 89))
 p.addLine(to: CGPoint(x: 201, y: 94))
 p.addLine(to: CGPoint(x: 194, y: 110))
 p.addLine(to: CGPoint(x: 192, y: 120))
 p.addLine(to: CGPoint(x: 192, y: 136))
 p.addLine(to: CGPoint(x: 196, y: 152))
 p.addLine(to: CGPoint(x: 201, y: 162))
 p.addLine(to: CGPoint(x: 215, y: 178))
 p.addLine(to: CGPoint(x: 223, y: 182))
 p.addLine(to: CGPoint(x: 224, y: 184))
 p.addLine(to: CGPoint(x: 238, y: 190))
 p.addLine(to: CGPoint(x: 248, y: 192))
 p.addLine(to: CGPoint(x: 264, y: 192))
 p.addLine(to: CGPoint(x: 274, y: 190))
 p.addLine(to: CGPoint(x: 288, y: 184))
 p.addLine(to: CGPoint(x: 289, y: 182))
 p.addLine(to: CGPoint(x: 297, y: 178))
 p.addLine(to: CGPoint(x: 306, y: 169))
 p.addLine(to: CGPoint(x: 310, y: 161))
 p.addLine(to: CGPoint(x: 312, y: 160))
 p.addLine(to: CGPoint(x: 318, y: 146))
 p.addLine(to: CGPoint(x: 320, y: 136))
 p.addLine(to: CGPoint(x: 320, y: 120))
 p.addLine(to: CGPoint(x: 318, y: 110))
 p.addLine(to: CGPoint(x: 312, y: 96))
 p.addLine(to: CGPoint(x: 310, y: 95))
 p.addLine(to: CGPoint(x: 306, y: 87))
 p.addLine(to: CGPoint(x: 297, y: 78))
 p.addLine(to: CGPoint(x: 295, y: 78))
 p.addLine(to: CGPoint(x: 290, y: 73))
 p.addLine(to: CGPoint(x: 274, y: 66))
 p.addLine(to: CGPoint(x: 264, y: 64))
 p.closeSubpath()
 p.move(to: CGPoint(x: 207, y: 277))
 p.addLine(to: CGPoint(x: 306, y: 278))
 p.addLine(to: CGPoint(x: 313, y: 282))
 p.addLine(to: CGPoint(x: 317, y: 287))
 p.addLine(to: CGPoint(x: 320, y: 294))
 p.addLine(to: CGPoint(x: 320, y: 303))
 p.addLine(to: CGPoint(x: 316, y: 312))
 p.addLine(to: CGPoint(x: 309, y: 318))
 p.addLine(to: CGPoint(x: 303, y: 320))
 p.addLine(to: CGPoint(x: 203, y: 320))
 p.addLine(to: CGPoint(x: 190, y: 322))
 p.addLine(to: CGPoint(x: 174, y: 327))
 p.addLine(to: CGPoint(x: 156, y: 336))
 p.addLine(to: CGPoint(x: 147, y: 344))
 p.addLine(to: CGPoint(x: 145, y: 344))
 p.addLine(to: CGPoint(x: 130, y: 359))
 p.addLine(to: CGPoint(x: 130, y: 361))
 p.addLine(to: CGPoint(x: 127, y: 363))
 p.addLine(to: CGPoint(x: 123, y: 371))
 p.addLine(to: CGPoint(x: 121, y: 372))
 p.addLine(to: CGPoint(x: 113, y: 389))
 p.addLine(to: CGPoint(x: 109, y: 402))
 p.addLine(to: CGPoint(x: 107, y: 414))
 p.addLine(to: CGPoint(x: 107, y: 433))
 p.addLine(to: CGPoint(x: 110, y: 439))
 p.addLine(to: CGPoint(x: 116, y: 445))
 p.addLine(to: CGPoint(x: 123, y: 448))
 p.addLine(to: CGPoint(x: 261, y: 448))
 p.addLine(to: CGPoint(x: 268, y: 451))
 p.addLine(to: CGPoint(x: 274, y: 457))
 p.addLine(to: CGPoint(x: 277, y: 463))
 p.addLine(to: CGPoint(x: 277, y: 475))
 p.addLine(to: CGPoint(x: 275, y: 480))
 p.addLine(to: CGPoint(x: 269, y: 487))
 p.addLine(to: CGPoint(x: 259, y: 491))
 p.addLine(to: CGPoint(x: 124, y: 491))
 p.addLine(to: CGPoint(x: 111, y: 489))
 p.addLine(to: CGPoint(x: 93, y: 481))
 p.addLine(to: CGPoint(x: 91, y: 478))
 p.addLine(to: CGPoint(x: 89, y: 478))
 p.addLine(to: CGPoint(x: 86, y: 474))
 p.addLine(to: CGPoint(x: 84, y: 474))
 p.addLine(to: CGPoint(x: 81, y: 471))
 p.addLine(to: CGPoint(x: 81, y: 469))
 p.addLine(to: CGPoint(x: 76, y: 465))
 p.addLine(to: CGPoint(x: 74, y: 460))
 p.addLine(to: CGPoint(x: 72, y: 459))
 p.addLine(to: CGPoint(x: 67, y: 448))
 p.addLine(to: CGPoint(x: 64, y: 435))
 p.addLine(to: CGPoint(x: 64, y: 415))
 p.addLine(to: CGPoint(x: 68, y: 390))
 p.addLine(to: CGPoint(x: 70, y: 387))
 p.addLine(to: CGPoint(x: 73, y: 374))
 p.addLine(to: CGPoint(x: 75, y: 372))
 p.addLine(to: CGPoint(x: 75, y: 369))
 p.addLine(to: CGPoint(x: 78, y: 365))
 p.addLine(to: CGPoint(x: 81, y: 356))
 p.addLine(to: CGPoint(x: 83, y: 355))
 p.addLine(to: CGPoint(x: 85, y: 349))
 p.addLine(to: CGPoint(x: 87, y: 348))
 p.addLine(to: CGPoint(x: 91, y: 340))
 p.addLine(to: CGPoint(x: 94, y: 338))
 p.addLine(to: CGPoint(x: 97, y: 332))
 p.addLine(to: CGPoint(x: 104, y: 326))
 p.addLine(to: CGPoint(x: 104, y: 324))
 p.addLine(to: CGPoint(x: 118, y: 311))
 p.addLine(to: CGPoint(x: 120, y: 311))
 p.addLine(to: CGPoint(x: 123, y: 307))
 p.addLine(to: CGPoint(x: 125, y: 307))
 p.addLine(to: CGPoint(x: 133, y: 300))
 p.addLine(to: CGPoint(x: 154, y: 289))
 p.addLine(to: CGPoint(x: 174, y: 282))
 p.closeSubpath()
 p.move(to: CGPoint(x: 401, y: 320))
 p.addLine(to: CGPoint(x: 410, y: 320))
 p.addLine(to: CGPoint(x: 417, y: 323))
 p.addLine(to: CGPoint(x: 422, y: 327))
 p.addLine(to: CGPoint(x: 426, y: 334))
 p.addLine(to: CGPoint(x: 427, y: 384))
 p.addLine(to: CGPoint(x: 474, y: 384))
 p.addLine(to: CGPoint(x: 486, y: 391))
 p.addLine(to: CGPoint(x: 491, y: 403))
 p.addLine(to: CGPoint(x: 489, y: 415))
 p.addLine(to: CGPoint(x: 479, y: 425))
 p.addLine(to: CGPoint(x: 472, y: 427))
 p.addLine(to: CGPoint(x: 427, y: 427))
 p.addLine(to: CGPoint(x: 426, y: 476))
 p.addLine(to: CGPoint(x: 423, y: 482))
 p.addLine(to: CGPoint(x: 418, y: 487))
 p.addLine(to: CGPoint(x: 408, y: 491))
 p.addLine(to: CGPoint(x: 398, y: 490))
 p.addLine(to: CGPoint(x: 394, y: 488))
 p.addLine(to: CGPoint(x: 389, y: 484))
 p.addLine(to: CGPoint(x: 385, y: 477))
 p.addLine(to: CGPoint(x: 384, y: 427))
 p.addLine(to: CGPoint(x: 334, y: 426))
 p.addLine(to: CGPoint(x: 325, y: 420))
 p.addLine(to: CGPoint(x: 320, y: 410))
 p.addLine(to: CGPoint(x: 320, y: 401))
 p.addLine(to: CGPoint(x: 322, y: 395))
 p.addLine(to: CGPoint(x: 328, y: 388))
 p.addLine(to: CGPoint(x: 330, y: 388))
 p.addLine(to: CGPoint(x: 333, y: 385))
 p.addLine(to: CGPoint(x: 384, y: 384))
 p.addLine(to: CGPoint(x: 385, y: 333))
 p.addLine(to: CGPoint(x: 392, y: 324))
 p.closeSubpath()
 case "Refresh0":
 p.move(to: CGPoint(x: 237, y: 43))
 p.addLine(to: CGPoint(x: 275, y: 43))
 p.addLine(to: CGPoint(x: 291, y: 45))
 p.addLine(to: CGPoint(x: 317, y: 51))
 p.addLine(to: CGPoint(x: 329, y: 55))
 p.addLine(to: CGPoint(x: 331, y: 57))
 p.addLine(to: CGPoint(x: 337, y: 58))
 p.addLine(to: CGPoint(x: 343, y: 62))
 p.addLine(to: CGPoint(x: 346, y: 62))
 p.addLine(to: CGPoint(x: 358, y: 68))
 p.addLine(to: CGPoint(x: 359, y: 70))
 p.addLine(to: CGPoint(x: 365, y: 72))
 p.addLine(to: CGPoint(x: 366, y: 74))
 p.addLine(to: CGPoint(x: 370, y: 75))
 p.addLine(to: CGPoint(x: 371, y: 77))
 p.addLine(to: CGPoint(x: 379, y: 81))
 p.addLine(to: CGPoint(x: 381, y: 84))
 p.addLine(to: CGPoint(x: 383, y: 84))
 p.addLine(to: CGPoint(x: 385, y: 87))
 p.addLine(to: CGPoint(x: 387, y: 87))
 p.addLine(to: CGPoint(x: 390, y: 91))
 p.addLine(to: CGPoint(x: 392, y: 91))
 p.addLine(to: CGPoint(x: 416, y: 114))
 p.addLine(to: CGPoint(x: 416, y: 116))
 p.addLine(to: CGPoint(x: 421, y: 120))
 p.addLine(to: CGPoint(x: 425, y: 127))
 p.addLine(to: CGPoint(x: 427, y: 127))
 p.addLine(to: CGPoint(x: 427, y: 101))
 p.addLine(to: CGPoint(x: 430, y: 94))
 p.addLine(to: CGPoint(x: 435, y: 89))
 p.addLine(to: CGPoint(x: 445, y: 85))
 p.addLine(to: CGPoint(x: 451, y: 85))
 p.addLine(to: CGPoint(x: 461, y: 89))
 p.addLine(to: CGPoint(x: 466, y: 94))
 p.addLine(to: CGPoint(x: 469, y: 101))
 p.addLine(to: CGPoint(x: 469, y: 198))
 p.addLine(to: CGPoint(x: 467, y: 203))
 p.addLine(to: CGPoint(x: 464, y: 205))
 p.addLine(to: CGPoint(x: 463, y: 208))
 p.addLine(to: CGPoint(x: 454, y: 213))
 p.addLine(to: CGPoint(x: 357, y: 213))
 p.addLine(to: CGPoint(x: 350, y: 210))
 p.addLine(to: CGPoint(x: 345, y: 205))
 p.addLine(to: CGPoint(x: 341, y: 195))
 p.addLine(to: CGPoint(x: 342, y: 185))
 p.addLine(to: CGPoint(x: 345, y: 179))
 p.addLine(to: CGPoint(x: 350, y: 174))
 p.addLine(to: CGPoint(x: 357, y: 171))
 p.addLine(to: CGPoint(x: 403, y: 171))
 p.addLine(to: CGPoint(x: 402, y: 167))
 p.addLine(to: CGPoint(x: 398, y: 163))
 p.addLine(to: CGPoint(x: 394, y: 155))
 p.addLine(to: CGPoint(x: 391, y: 153))
 p.addLine(to: CGPoint(x: 391, y: 151))
 p.addLine(to: CGPoint(x: 387, y: 148))
 p.addLine(to: CGPoint(x: 387, y: 146))
 p.addLine(to: CGPoint(x: 366, y: 125))
 p.addLine(to: CGPoint(x: 364, y: 125))
 p.addLine(to: CGPoint(x: 357, y: 118))
 p.addLine(to: CGPoint(x: 352, y: 116))
 p.addLine(to: CGPoint(x: 345, y: 110))
 p.addLine(to: CGPoint(x: 341, y: 109))
 p.addLine(to: CGPoint(x: 340, y: 107))
 p.addLine(to: CGPoint(x: 324, y: 99))
 p.addLine(to: CGPoint(x: 289, y: 88))
 p.addLine(to: CGPoint(x: 263, y: 85))
 p.addLine(to: CGPoint(x: 248, y: 85))
 p.addLine(to: CGPoint(x: 223, y: 88))
 p.addLine(to: CGPoint(x: 200, y: 94))
 p.addLine(to: CGPoint(x: 198, y: 96))
 p.addLine(to: CGPoint(x: 192, y: 97))
 p.addLine(to: CGPoint(x: 171, y: 107))
 p.addLine(to: CGPoint(x: 170, y: 109))
 p.addLine(to: CGPoint(x: 166, y: 110))
 p.addLine(to: CGPoint(x: 162, y: 114))
 p.addLine(to: CGPoint(x: 154, y: 118))
 p.addLine(to: CGPoint(x: 126, y: 144))
 p.addLine(to: CGPoint(x: 126, y: 146))
 p.addLine(to: CGPoint(x: 122, y: 149))
 p.addLine(to: CGPoint(x: 122, y: 151))
 p.addLine(to: CGPoint(x: 119, y: 153))
 p.addLine(to: CGPoint(x: 119, y: 155))
 p.addLine(to: CGPoint(x: 116, y: 157))
 p.addLine(to: CGPoint(x: 112, y: 165))
 p.addLine(to: CGPoint(x: 110, y: 166))
 p.addLine(to: CGPoint(x: 97, y: 192))
 p.addLine(to: CGPoint(x: 91, y: 210))
 p.addLine(to: CGPoint(x: 90, y: 218))
 p.addLine(to: CGPoint(x: 85, y: 228))
 p.addLine(to: CGPoint(x: 78, y: 233))
 p.addLine(to: CGPoint(x: 71, y: 235))
 p.addLine(to: CGPoint(x: 62, y: 234))
 p.addLine(to: CGPoint(x: 56, y: 231))
 p.addLine(to: CGPoint(x: 51, y: 226))
 p.addLine(to: CGPoint(x: 47, y: 215))
 p.addLine(to: CGPoint(x: 49, y: 202))
 p.addLine(to: CGPoint(x: 56, y: 180))
 p.addLine(to: CGPoint(x: 74, y: 143))
 p.addLine(to: CGPoint(x: 78, y: 139))
 p.addLine(to: CGPoint(x: 82, y: 131))
 p.addLine(to: CGPoint(x: 85, y: 129))
 p.addLine(to: CGPoint(x: 85, y: 127))
 p.addLine(to: CGPoint(x: 88, y: 125))
 p.addLine(to: CGPoint(x: 88, y: 123))
 p.addLine(to: CGPoint(x: 92, y: 120))
 p.addLine(to: CGPoint(x: 92, y: 118))
 p.addLine(to: CGPoint(x: 100, y: 111))
 p.addLine(to: CGPoint(x: 100, y: 109))
 p.addLine(to: CGPoint(x: 131, y: 82))
 p.addLine(to: CGPoint(x: 133, y: 82))
 p.addLine(to: CGPoint(x: 143, y: 74))
 p.addLine(to: CGPoint(x: 147, y: 73))
 p.addLine(to: CGPoint(x: 148, y: 71))
 p.addLine(to: CGPoint(x: 156, y: 68))
 p.addLine(to: CGPoint(x: 157, y: 66))
 p.addLine(to: CGPoint(x: 163, y: 63))
 p.addLine(to: CGPoint(x: 166, y: 63))
 p.addLine(to: CGPoint(x: 172, y: 59))
 p.addLine(to: CGPoint(x: 198, y: 50))
 p.closeSubpath()
 p.move(to: CGPoint(x: 440, y: 277))
 p.addLine(to: CGPoint(x: 446, y: 277))
 p.addLine(to: CGPoint(x: 456, y: 281))
 p.addLine(to: CGPoint(x: 461, y: 286))
 p.addLine(to: CGPoint(x: 464, y: 292))
 p.addLine(to: CGPoint(x: 465, y: 300))
 p.addLine(to: CGPoint(x: 456, y: 332))
 p.addLine(to: CGPoint(x: 438, y: 369))
 p.addLine(to: CGPoint(x: 434, y: 373))
 p.addLine(to: CGPoint(x: 430, y: 381))
 p.addLine(to: CGPoint(x: 427, y: 383))
 p.addLine(to: CGPoint(x: 427, y: 385))
 p.addLine(to: CGPoint(x: 424, y: 387))
 p.addLine(to: CGPoint(x: 424, y: 389))
 p.addLine(to: CGPoint(x: 419, y: 393))
 p.addLine(to: CGPoint(x: 419, y: 395))
 p.addLine(to: CGPoint(x: 394, y: 420))
 p.addLine(to: CGPoint(x: 392, y: 420))
 p.addLine(to: CGPoint(x: 389, y: 424))
 p.addLine(to: CGPoint(x: 387, y: 424))
 p.addLine(to: CGPoint(x: 381, y: 430))
 p.addLine(to: CGPoint(x: 376, y: 432))
 p.addLine(to: CGPoint(x: 369, y: 438))
 p.addLine(to: CGPoint(x: 365, y: 439))
 p.addLine(to: CGPoint(x: 364, y: 441))
 p.addLine(to: CGPoint(x: 356, y: 444))
 p.addLine(to: CGPoint(x: 355, y: 446))
 p.addLine(to: CGPoint(x: 349, y: 449))
 p.addLine(to: CGPoint(x: 346, y: 449))
 p.addLine(to: CGPoint(x: 340, y: 453))
 p.addLine(to: CGPoint(x: 329, y: 456))
 p.addLine(to: CGPoint(x: 327, y: 458))
 p.addLine(to: CGPoint(x: 302, y: 465))
 p.addLine(to: CGPoint(x: 275, y: 469))
 p.addLine(to: CGPoint(x: 237, y: 469))
 p.addLine(to: CGPoint(x: 221, y: 467))
 p.addLine(to: CGPoint(x: 195, y: 461))
 p.addLine(to: CGPoint(x: 175, y: 454))
 p.addLine(to: CGPoint(x: 171, y: 451))
 p.addLine(to: CGPoint(x: 168, y: 451))
 p.addLine(to: CGPoint(x: 133, y: 431))
 p.addLine(to: CGPoint(x: 122, y: 421))
 p.addLine(to: CGPoint(x: 120, y: 421))
 p.addLine(to: CGPoint(x: 114, y: 414))
 p.addLine(to: CGPoint(x: 112, y: 414))
 p.addLine(to: CGPoint(x: 92, y: 393))
 p.addLine(to: CGPoint(x: 92, y: 391))
 p.addLine(to: CGPoint(x: 88, y: 388))
 p.addLine(to: CGPoint(x: 86, y: 384))
 p.addLine(to: CGPoint(x: 85, y: 411))
 p.addLine(to: CGPoint(x: 83, y: 416))
 p.addLine(to: CGPoint(x: 77, y: 423))
 p.addLine(to: CGPoint(x: 67, y: 427))
 p.addLine(to: CGPoint(x: 57, y: 426))
 p.addLine(to: CGPoint(x: 51, y: 423))
 p.addLine(to: CGPoint(x: 44, y: 414))
 p.addLine(to: CGPoint(x: 43, y: 314))
 p.addLine(to: CGPoint(x: 47, y: 306))
 p.addLine(to: CGPoint(x: 55, y: 300))
 p.addLine(to: CGPoint(x: 155, y: 299))
 p.addLine(to: CGPoint(x: 162, y: 302))
 p.addLine(to: CGPoint(x: 167, y: 307))
 p.addLine(to: CGPoint(x: 171, y: 317))
 p.addLine(to: CGPoint(x: 170, y: 327))
 p.addLine(to: CGPoint(x: 163, y: 337))
 p.addLine(to: CGPoint(x: 155, y: 341))
 p.addLine(to: CGPoint(x: 109, y: 341))
 p.addLine(to: CGPoint(x: 112, y: 348))
 p.addLine(to: CGPoint(x: 114, y: 349))
 p.addLine(to: CGPoint(x: 118, y: 357))
 p.addLine(to: CGPoint(x: 121, y: 359))
 p.addLine(to: CGPoint(x: 121, y: 361))
 p.addLine(to: CGPoint(x: 125, y: 364))
 p.addLine(to: CGPoint(x: 125, y: 366))
 p.addLine(to: CGPoint(x: 135, y: 375))
 p.addLine(to: CGPoint(x: 136, y: 378))
 p.addLine(to: CGPoint(x: 138, y: 378))
 p.addLine(to: CGPoint(x: 146, y: 387))
 p.addLine(to: CGPoint(x: 148, y: 387))
 p.addLine(to: CGPoint(x: 156, y: 395))
 p.addLine(to: CGPoint(x: 164, y: 399))
 p.addLine(to: CGPoint(x: 165, y: 401))
 p.addLine(to: CGPoint(x: 169, y: 402))
 p.addLine(to: CGPoint(x: 170, y: 404))
 p.addLine(to: CGPoint(x: 176, y: 406))
 p.addLine(to: CGPoint(x: 177, y: 408))
 p.addLine(to: CGPoint(x: 184, y: 410))
 p.addLine(to: CGPoint(x: 190, y: 414))
 p.addLine(to: CGPoint(x: 223, y: 424))
 p.addLine(to: CGPoint(x: 249, y: 427))
 p.addLine(to: CGPoint(x: 264, y: 427))
 p.addLine(to: CGPoint(x: 294, y: 423))
 p.addLine(to: CGPoint(x: 320, y: 415))
 p.addLine(to: CGPoint(x: 346, y: 402))
 p.addLine(to: CGPoint(x: 350, y: 398))
 p.addLine(to: CGPoint(x: 358, y: 394))
 p.addLine(to: CGPoint(x: 360, y: 391))
 p.addLine(to: CGPoint(x: 362, y: 391))
 p.addLine(to: CGPoint(x: 366, y: 386))
 p.addLine(to: CGPoint(x: 368, y: 386))
 p.addLine(to: CGPoint(x: 386, y: 368))
 p.addLine(to: CGPoint(x: 386, y: 366))
 p.addLine(to: CGPoint(x: 396, y: 355))
 p.addLine(to: CGPoint(x: 400, y: 347))
 p.addLine(to: CGPoint(x: 402, y: 346))
 p.addLine(to: CGPoint(x: 404, y: 340))
 p.addLine(to: CGPoint(x: 406, y: 339))
 p.addLine(to: CGPoint(x: 416, y: 317))
 p.addLine(to: CGPoint(x: 424, y: 288))
 p.addLine(to: CGPoint(x: 429, y: 282))
 p.closeSubpath()
 case "Settings0":
 p.move(to: CGPoint(x: 235, y: 0))
 p.addLine(to: CGPoint(x: 277, y: 0))
 p.addLine(to: CGPoint(x: 288, y: 3))
 p.addLine(to: CGPoint(x: 295, y: 7))
 p.addLine(to: CGPoint(x: 303, y: 14))
 p.addLine(to: CGPoint(x: 303, y: 16))
 p.addLine(to: CGPoint(x: 306, y: 18))
 p.addLine(to: CGPoint(x: 310, y: 26))
 p.addLine(to: CGPoint(x: 317, y: 63))
 p.addLine(to: CGPoint(x: 334, y: 68))
 p.addLine(to: CGPoint(x: 349, y: 76))
 p.addLine(to: CGPoint(x: 354, y: 74))
 p.addLine(to: CGPoint(x: 356, y: 71))
 p.addLine(to: CGPoint(x: 364, y: 67))
 p.addLine(to: CGPoint(x: 366, y: 64))
 p.addLine(to: CGPoint(x: 374, y: 60))
 p.addLine(to: CGPoint(x: 375, y: 58))
 p.addLine(to: CGPoint(x: 386, y: 53))
 p.addLine(to: CGPoint(x: 392, y: 52))
 p.addLine(to: CGPoint(x: 402, y: 52))
 p.addLine(to: CGPoint(x: 411, y: 54))
 p.addLine(to: CGPoint(x: 421, y: 59))
 p.addLine(to: CGPoint(x: 425, y: 64))
 p.addLine(to: CGPoint(x: 427, y: 64))
 p.addLine(to: CGPoint(x: 453, y: 91))
 p.addLine(to: CGPoint(x: 459, y: 104))
 p.addLine(to: CGPoint(x: 460, y: 120))
 p.addLine(to: CGPoint(x: 457, y: 131))
 p.addLine(to: CGPoint(x: 452, y: 140))
 p.addLine(to: CGPoint(x: 450, y: 141))
 p.addLine(to: CGPoint(x: 450, y: 143))
 p.addLine(to: CGPoint(x: 448, y: 144))
 p.addLine(to: CGPoint(x: 448, y: 146))
 p.addLine(to: CGPoint(x: 445, y: 148))
 p.addLine(to: CGPoint(x: 441, y: 156))
 p.addLine(to: CGPoint(x: 436, y: 161))
 p.addLine(to: CGPoint(x: 438, y: 168))
 p.addLine(to: CGPoint(x: 444, y: 178))
 p.addLine(to: CGPoint(x: 449, y: 195))
 p.addLine(to: CGPoint(x: 479, y: 200))
 p.addLine(to: CGPoint(x: 494, y: 206))
 p.addLine(to: CGPoint(x: 503, y: 214))
 p.addLine(to: CGPoint(x: 505, y: 219))
 p.addLine(to: CGPoint(x: 507, y: 220))
 p.addLine(to: CGPoint(x: 512, y: 235))
 p.addLine(to: CGPoint(x: 512, y: 277))
 p.addLine(to: CGPoint(x: 507, y: 292))
 p.addLine(to: CGPoint(x: 498, y: 303))
 p.addLine(to: CGPoint(x: 496, y: 303))
 p.addLine(to: CGPoint(x: 494, y: 306))
 p.addLine(to: CGPoint(x: 486, y: 310))
 p.addLine(to: CGPoint(x: 479, y: 312))
 p.addLine(to: CGPoint(x: 473, y: 312))
 p.addLine(to: CGPoint(x: 468, y: 310))
 p.addLine(to: CGPoint(x: 463, y: 303))
 p.addLine(to: CGPoint(x: 463, y: 295))
 p.addLine(to: CGPoint(x: 468, y: 288))
 p.addLine(to: CGPoint(x: 480, y: 284))
 p.addLine(to: CGPoint(x: 485, y: 278))
 p.addLine(to: CGPoint(x: 486, y: 274))
 p.addLine(to: CGPoint(x: 485, y: 234))
 p.addLine(to: CGPoint(x: 480, y: 228))
 p.addLine(to: CGPoint(x: 472, y: 225))
 p.addLine(to: CGPoint(x: 460, y: 224))
 p.addLine(to: CGPoint(x: 432, y: 218))
 p.addLine(to: CGPoint(x: 427, y: 212))
 p.addLine(to: CGPoint(x: 420, y: 188))
 p.addLine(to: CGPoint(x: 408, y: 166))
 p.addLine(to: CGPoint(x: 408, y: 157))
 p.addLine(to: CGPoint(x: 410, y: 153))
 p.addLine(to: CGPoint(x: 412, y: 152))
 p.addLine(to: CGPoint(x: 416, y: 144))
 p.addLine(to: CGPoint(x: 419, y: 142))
 p.addLine(to: CGPoint(x: 419, y: 140))
 p.addLine(to: CGPoint(x: 424, y: 135))
 p.addLine(to: CGPoint(x: 424, y: 133))
 p.addLine(to: CGPoint(x: 426, y: 132))
 p.addLine(to: CGPoint(x: 426, y: 130))
 p.addLine(to: CGPoint(x: 433, y: 121))
 p.addLine(to: CGPoint(x: 434, y: 112))
 p.addLine(to: CGPoint(x: 430, y: 104))
 p.addLine(to: CGPoint(x: 408, y: 82))
 p.addLine(to: CGPoint(x: 400, y: 78))
 p.addLine(to: CGPoint(x: 394, y: 78))
 p.addLine(to: CGPoint(x: 387, y: 81))
 p.addLine(to: CGPoint(x: 385, y: 84))
 p.addLine(to: CGPoint(x: 383, y: 84))
 p.addLine(to: CGPoint(x: 375, y: 91))
 p.addLine(to: CGPoint(x: 373, y: 91))
 p.addLine(to: CGPoint(x: 368, y: 96))
 p.addLine(to: CGPoint(x: 366, y: 96))
 p.addLine(to: CGPoint(x: 365, y: 98))
 p.addLine(to: CGPoint(x: 363, y: 98))
 p.addLine(to: CGPoint(x: 355, y: 104))
 p.addLine(to: CGPoint(x: 346, y: 104))
 p.addLine(to: CGPoint(x: 324, y: 92))
 p.addLine(to: CGPoint(x: 298, y: 84))
 p.addLine(to: CGPoint(x: 293, y: 78))
 p.addLine(to: CGPoint(x: 292, y: 74))
 p.addLine(to: CGPoint(x: 286, y: 36))
 p.addLine(to: CGPoint(x: 284, y: 32))
 p.addLine(to: CGPoint(x: 278, y: 27))
 p.addLine(to: CGPoint(x: 238, y: 26))
 p.addLine(to: CGPoint(x: 231, y: 29))
 p.addLine(to: CGPoint(x: 228, y: 32))
 p.addLine(to: CGPoint(x: 225, y: 40))
 p.addLine(to: CGPoint(x: 224, y: 52))
 p.addLine(to: CGPoint(x: 218, y: 80))
 p.addLine(to: CGPoint(x: 212, y: 85))
 p.addLine(to: CGPoint(x: 188, y: 92))
 p.addLine(to: CGPoint(x: 166, y: 104))
 p.addLine(to: CGPoint(x: 157, y: 104))
 p.addLine(to: CGPoint(x: 153, y: 102))
 p.addLine(to: CGPoint(x: 152, y: 100))
 p.addLine(to: CGPoint(x: 144, y: 96))
 p.addLine(to: CGPoint(x: 142, y: 93))
 p.addLine(to: CGPoint(x: 137, y: 91))
 p.addLine(to: CGPoint(x: 135, y: 88))
 p.addLine(to: CGPoint(x: 127, y: 84))
 p.addLine(to: CGPoint(x: 125, y: 81))
 p.addLine(to: CGPoint(x: 118, y: 78))
 p.addLine(to: CGPoint(x: 112, y: 78))
 p.addLine(to: CGPoint(x: 104, y: 82))
 p.addLine(to: CGPoint(x: 82, y: 104))
 p.addLine(to: CGPoint(x: 78, y: 112))
 p.addLine(to: CGPoint(x: 79, y: 121))
 p.addLine(to: CGPoint(x: 104, y: 157))
 p.addLine(to: CGPoint(x: 104, y: 166))
 p.addLine(to: CGPoint(x: 92, y: 188))
 p.addLine(to: CGPoint(x: 84, y: 214))
 p.addLine(to: CGPoint(x: 78, y: 219))
 p.addLine(to: CGPoint(x: 74, y: 220))
 p.addLine(to: CGPoint(x: 36, y: 226))
 p.addLine(to: CGPoint(x: 29, y: 231))
 p.addLine(to: CGPoint(x: 26, y: 238))
 p.addLine(to: CGPoint(x: 26, y: 274))
 p.addLine(to: CGPoint(x: 29, y: 281))
 p.addLine(to: CGPoint(x: 32, y: 284))
 p.addLine(to: CGPoint(x: 40, y: 287))
 p.addLine(to: CGPoint(x: 69, y: 291))
 p.addLine(to: CGPoint(x: 81, y: 295))
 p.addLine(to: CGPoint(x: 86, y: 303))
 p.addLine(to: CGPoint(x: 87, y: 310))
 p.addLine(to: CGPoint(x: 91, y: 318))
 p.addLine(to: CGPoint(x: 92, y: 324))
 p.addLine(to: CGPoint(x: 96, y: 330))
 p.addLine(to: CGPoint(x: 96, y: 333))
 p.addLine(to: CGPoint(x: 104, y: 346))
 p.addLine(to: CGPoint(x: 104, y: 355))
 p.addLine(to: CGPoint(x: 102, y: 359))
 p.addLine(to: CGPoint(x: 100, y: 360))
 p.addLine(to: CGPoint(x: 96, y: 368))
 p.addLine(to: CGPoint(x: 93, y: 370))
 p.addLine(to: CGPoint(x: 93, y: 372))
 p.addLine(to: CGPoint(x: 88, y: 377))
 p.addLine(to: CGPoint(x: 88, y: 379))
 p.addLine(to: CGPoint(x: 86, y: 380))
 p.addLine(to: CGPoint(x: 86, y: 382))
 p.addLine(to: CGPoint(x: 79, y: 391))
 p.addLine(to: CGPoint(x: 79, y: 403))
 p.addLine(to: CGPoint(x: 82, y: 406))
 p.addLine(to: CGPoint(x: 82, y: 408))
 p.addLine(to: CGPoint(x: 104, y: 430))
 p.addLine(to: CGPoint(x: 112, y: 434))
 p.addLine(to: CGPoint(x: 118, y: 434))
 p.addLine(to: CGPoint(x: 125, y: 431))
 p.addLine(to: CGPoint(x: 127, y: 428))
 p.addLine(to: CGPoint(x: 129, y: 428))
 p.addLine(to: CGPoint(x: 137, y: 421))
 p.addLine(to: CGPoint(x: 139, y: 421))
 p.addLine(to: CGPoint(x: 144, y: 416))
 p.addLine(to: CGPoint(x: 146, y: 416))
 p.addLine(to: CGPoint(x: 147, y: 414))
 p.addLine(to: CGPoint(x: 149, y: 414))
 p.addLine(to: CGPoint(x: 157, y: 408))
 p.addLine(to: CGPoint(x: 166, y: 408))
 p.addLine(to: CGPoint(x: 188, y: 420))
 p.addLine(to: CGPoint(x: 214, y: 428))
 p.addLine(to: CGPoint(x: 219, y: 434))
 p.addLine(to: CGPoint(x: 220, y: 438))
 p.addLine(to: CGPoint(x: 226, y: 476))
 p.addLine(to: CGPoint(x: 228, y: 480))
 p.addLine(to: CGPoint(x: 234, y: 485))
 p.addLine(to: CGPoint(x: 278, y: 485))
 p.addLine(to: CGPoint(x: 284, y: 480))
 p.addLine(to: CGPoint(x: 287, y: 470))
 p.addLine(to: CGPoint(x: 291, y: 465))
 p.addLine(to: CGPoint(x: 295, y: 463))
 p.addLine(to: CGPoint(x: 303, y: 463))
 p.addLine(to: CGPoint(x: 307, y: 465))
 p.addLine(to: CGPoint(x: 311, y: 470))
 p.addLine(to: CGPoint(x: 312, y: 479))
 p.addLine(to: CGPoint(x: 306, y: 494))
 p.addLine(to: CGPoint(x: 298, y: 503))
 p.addLine(to: CGPoint(x: 293, y: 505))
 p.addLine(to: CGPoint(x: 292, y: 507))
 p.addLine(to: CGPoint(x: 277, y: 512))
 p.addLine(to: CGPoint(x: 235, y: 512))
 p.addLine(to: CGPoint(x: 224, y: 509))
 p.addLine(to: CGPoint(x: 217, y: 505))
 p.addLine(to: CGPoint(x: 209, y: 498))
 p.addLine(to: CGPoint(x: 209, y: 496))
 p.addLine(to: CGPoint(x: 206, y: 494))
 p.addLine(to: CGPoint(x: 202, y: 486))
 p.addLine(to: CGPoint(x: 195, y: 449))
 p.addLine(to: CGPoint(x: 178, y: 444))
 p.addLine(to: CGPoint(x: 163, y: 436))
 p.addLine(to: CGPoint(x: 158, y: 438))
 p.addLine(to: CGPoint(x: 156, y: 441))
 p.addLine(to: CGPoint(x: 148, y: 445))
 p.addLine(to: CGPoint(x: 146, y: 448))
 p.addLine(to: CGPoint(x: 138, y: 452))
 p.addLine(to: CGPoint(x: 137, y: 454))
 p.addLine(to: CGPoint(x: 126, y: 459))
 p.addLine(to: CGPoint(x: 120, y: 460))
 p.addLine(to: CGPoint(x: 110, y: 460))
 p.addLine(to: CGPoint(x: 101, y: 458))
 p.addLine(to: CGPoint(x: 91, y: 453))
 p.addLine(to: CGPoint(x: 87, y: 448))
 p.addLine(to: CGPoint(x: 85, y: 448))
 p.addLine(to: CGPoint(x: 59, y: 421))
 p.addLine(to: CGPoint(x: 53, y: 408))
 p.addLine(to: CGPoint(x: 52, y: 392))
 p.addLine(to: CGPoint(x: 55, y: 381))
 p.addLine(to: CGPoint(x: 60, y: 372))
 p.addLine(to: CGPoint(x: 62, y: 371))
 p.addLine(to: CGPoint(x: 62, y: 369))
 p.addLine(to: CGPoint(x: 64, y: 368))
 p.addLine(to: CGPoint(x: 64, y: 366))
 p.addLine(to: CGPoint(x: 67, y: 364))
 p.addLine(to: CGPoint(x: 71, y: 356))
 p.addLine(to: CGPoint(x: 76, y: 351))
 p.addLine(to: CGPoint(x: 74, y: 344))
 p.addLine(to: CGPoint(x: 68, y: 334))
 p.addLine(to: CGPoint(x: 63, y: 317))
 p.addLine(to: CGPoint(x: 33, y: 312))
 p.addLine(to: CGPoint(x: 18, y: 306))
 p.addLine(to: CGPoint(x: 9, y: 298))
 p.addLine(to: CGPoint(x: 7, y: 293))
 p.addLine(to: CGPoint(x: 5, y: 292))
 p.addLine(to: CGPoint(x: 0, y: 277))
 p.addLine(to: CGPoint(x: 0, y: 235))
 p.addLine(to: CGPoint(x: 3, y: 224))
 p.addLine(to: CGPoint(x: 7, y: 217))
 p.addLine(to: CGPoint(x: 14, y: 209))
 p.addLine(to: CGPoint(x: 16, y: 209))
 p.addLine(to: CGPoint(x: 18, y: 206))
 p.addLine(to: CGPoint(x: 26, y: 202))
 p.addLine(to: CGPoint(x: 63, y: 195))
 p.addLine(to: CGPoint(x: 68, y: 178))
 p.addLine(to: CGPoint(x: 76, y: 163))
 p.addLine(to: CGPoint(x: 74, y: 158))
 p.addLine(to: CGPoint(x: 71, y: 156))
 p.addLine(to: CGPoint(x: 67, y: 148))
 p.addLine(to: CGPoint(x: 64, y: 146))
 p.addLine(to: CGPoint(x: 60, y: 138))
 p.addLine(to: CGPoint(x: 58, y: 137))
 p.addLine(to: CGPoint(x: 53, y: 126))
 p.addLine(to: CGPoint(x: 52, y: 120))
 p.addLine(to: CGPoint(x: 52, y: 110))
 p.addLine(to: CGPoint(x: 54, y: 101))
 p.addLine(to: CGPoint(x: 59, y: 91))
 p.addLine(to: CGPoint(x: 64, y: 87))
 p.addLine(to: CGPoint(x: 64, y: 85))
 p.addLine(to: CGPoint(x: 91, y: 59))
 p.addLine(to: CGPoint(x: 104, y: 53))
 p.addLine(to: CGPoint(x: 120, y: 52))
 p.addLine(to: CGPoint(x: 131, y: 55))
 p.addLine(to: CGPoint(x: 140, y: 60))
 p.addLine(to: CGPoint(x: 141, y: 62))
 p.addLine(to: CGPoint(x: 143, y: 62))
 p.addLine(to: CGPoint(x: 144, y: 64))
 p.addLine(to: CGPoint(x: 146, y: 64))
 p.addLine(to: CGPoint(x: 148, y: 67))
 p.addLine(to: CGPoint(x: 156, y: 71))
 p.addLine(to: CGPoint(x: 161, y: 76))
 p.addLine(to: CGPoint(x: 168, y: 74))
 p.addLine(to: CGPoint(x: 178, y: 68))
 p.addLine(to: CGPoint(x: 195, y: 63))
 p.addLine(to: CGPoint(x: 200, y: 33))
 p.addLine(to: CGPoint(x: 206, y: 18))
 p.addLine(to: CGPoint(x: 214, y: 9))
 p.addLine(to: CGPoint(x: 219, y: 7))
 p.addLine(to: CGPoint(x: 220, y: 5))
 p.closeSubpath()
 p.move(to: CGPoint(x: 242, y: 129))
 p.addLine(to: CGPoint(x: 265, y: 129))
 p.addLine(to: CGPoint(x: 278, y: 131))
 p.addLine(to: CGPoint(x: 299, y: 137))
 p.addLine(to: CGPoint(x: 325, y: 151))
 p.addLine(to: CGPoint(x: 349, y: 173))
 p.addLine(to: CGPoint(x: 349, y: 175))
 p.addLine(to: CGPoint(x: 352, y: 177))
 p.addLine(to: CGPoint(x: 352, y: 179))
 p.addLine(to: CGPoint(x: 355, y: 181))
 p.addLine(to: CGPoint(x: 360, y: 191))
 p.addLine(to: CGPoint(x: 362, y: 192))
 p.addLine(to: CGPoint(x: 368, y: 204))
 p.addLine(to: CGPoint(x: 374, y: 222))
 p.addLine(to: CGPoint(x: 377, y: 238))
 p.addLine(to: CGPoint(x: 377, y: 277))
 p.addLine(to: CGPoint(x: 382, y: 293))
 p.addLine(to: CGPoint(x: 384, y: 294))
 p.addLine(to: CGPoint(x: 387, y: 301))
 p.addLine(to: CGPoint(x: 394, y: 307))
 p.addLine(to: CGPoint(x: 394, y: 309))
 p.addLine(to: CGPoint(x: 477, y: 393))
 p.addLine(to: CGPoint(x: 479, y: 399))
 p.addLine(to: CGPoint(x: 478, y: 406))
 p.addLine(to: CGPoint(x: 471, y: 413))
 p.addLine(to: CGPoint(x: 465, y: 414))
 p.addLine(to: CGPoint(x: 457, y: 411))
 p.addLine(to: CGPoint(x: 449, y: 403))
 p.addLine(to: CGPoint(x: 449, y: 401))
 p.addLine(to: CGPoint(x: 368, y: 319))
 p.addLine(to: CGPoint(x: 366, y: 314))
 p.addLine(to: CGPoint(x: 363, y: 312))
 p.addLine(to: CGPoint(x: 361, y: 306))
 p.addLine(to: CGPoint(x: 359, y: 305))
 p.addLine(to: CGPoint(x: 353, y: 289))
 p.addLine(to: CGPoint(x: 351, y: 279))
 p.addLine(to: CGPoint(x: 351, y: 240))
 p.addLine(to: CGPoint(x: 346, y: 219))
 p.addLine(to: CGPoint(x: 343, y: 215))
 p.addLine(to: CGPoint(x: 343, y: 212))
 p.addLine(to: CGPoint(x: 339, y: 204))
 p.addLine(to: CGPoint(x: 337, y: 203))
 p.addLine(to: CGPoint(x: 336, y: 199))
 p.addLine(to: CGPoint(x: 333, y: 197))
 p.addLine(to: CGPoint(x: 331, y: 192))
 p.addLine(to: CGPoint(x: 315, y: 176))
 p.addLine(to: CGPoint(x: 313, y: 176))
 p.addLine(to: CGPoint(x: 305, y: 169))
 p.addLine(to: CGPoint(x: 286, y: 160))
 p.addLine(to: CGPoint(x: 270, y: 156))
 p.addLine(to: CGPoint(x: 248, y: 155))
 p.addLine(to: CGPoint(x: 248, y: 157))
 p.addLine(to: CGPoint(x: 282, y: 190))
 p.addLine(to: CGPoint(x: 282, y: 192))
 p.addLine(to: CGPoint(x: 286, y: 195))
 p.addLine(to: CGPoint(x: 291, y: 204))
 p.addLine(to: CGPoint(x: 294, y: 214))
 p.addLine(to: CGPoint(x: 294, y: 228))
 p.addLine(to: CGPoint(x: 291, y: 239))
 p.addLine(to: CGPoint(x: 287, y: 247))
 p.addLine(to: CGPoint(x: 282, y: 251))
 p.addLine(to: CGPoint(x: 282, y: 253))
 p.addLine(to: CGPoint(x: 246, y: 287))
 p.addLine(to: CGPoint(x: 231, y: 293))
 p.addLine(to: CGPoint(x: 221, y: 294))
 p.addLine(to: CGPoint(x: 212, y: 293))
 p.addLine(to: CGPoint(x: 196, y: 286))
 p.addLine(to: CGPoint(x: 163, y: 254))
 p.addLine(to: CGPoint(x: 163, y: 252))
 p.addLine(to: CGPoint(x: 157, y: 246))
 p.addLine(to: CGPoint(x: 155, y: 246))
 p.addLine(to: CGPoint(x: 156, y: 271))
 p.addLine(to: CGPoint(x: 165, y: 298))
 p.addLine(to: CGPoint(x: 167, y: 299))
 p.addLine(to: CGPoint(x: 169, y: 305))
 p.addLine(to: CGPoint(x: 176, y: 313))
 p.addLine(to: CGPoint(x: 176, y: 315))
 p.addLine(to: CGPoint(x: 182, y: 320))
 p.addLine(to: CGPoint(x: 182, y: 322))
 p.addLine(to: CGPoint(x: 184, y: 322))
 p.addLine(to: CGPoint(x: 196, y: 334))
 p.addLine(to: CGPoint(x: 200, y: 335))
 p.addLine(to: CGPoint(x: 204, y: 339))
 p.addLine(to: CGPoint(x: 214, y: 344))
 p.addLine(to: CGPoint(x: 239, y: 351))
 p.addLine(to: CGPoint(x: 273, y: 351))
 p.addLine(to: CGPoint(x: 285, y: 353))
 p.addLine(to: CGPoint(x: 301, y: 359))
 p.addLine(to: CGPoint(x: 304, y: 362))
 p.addLine(to: CGPoint(x: 308, y: 363))
 p.addLine(to: CGPoint(x: 309, y: 365))
 p.addLine(to: CGPoint(x: 311, y: 365))
 p.addLine(to: CGPoint(x: 313, y: 368))
 p.addLine(to: CGPoint(x: 315, y: 368))
 p.addLine(to: CGPoint(x: 407, y: 462))
 p.addLine(to: CGPoint(x: 409, y: 469))
 p.addLine(to: CGPoint(x: 408, y: 474))
 p.addLine(to: CGPoint(x: 406, y: 478))
 p.addLine(to: CGPoint(x: 400, y: 482))
 p.addLine(to: CGPoint(x: 391, y: 482))
 p.addLine(to: CGPoint(x: 387, y: 480))
 p.addLine(to: CGPoint(x: 378, y: 471))
 p.addLine(to: CGPoint(x: 378, y: 469))
 p.addLine(to: CGPoint(x: 345, y: 437))
 p.addLine(to: CGPoint(x: 345, y: 435))
 p.addLine(to: CGPoint(x: 312, y: 403))
 p.addLine(to: CGPoint(x: 312, y: 401))
 p.addLine(to: CGPoint(x: 301, y: 390))
 p.addLine(to: CGPoint(x: 299, y: 390))
 p.addLine(to: CGPoint(x: 291, y: 383))
 p.addLine(to: CGPoint(x: 272, y: 377))
 p.addLine(to: CGPoint(x: 238, y: 377))
 p.addLine(to: CGPoint(x: 222, y: 374))
 p.addLine(to: CGPoint(x: 204, y: 368))
 p.addLine(to: CGPoint(x: 181, y: 355))
 p.addLine(to: CGPoint(x: 179, y: 352))
 p.addLine(to: CGPoint(x: 173, y: 349))
 p.addLine(to: CGPoint(x: 154, y: 329))
 p.addLine(to: CGPoint(x: 154, y: 327))
 p.addLine(to: CGPoint(x: 151, y: 325))
 p.addLine(to: CGPoint(x: 148, y: 318))
 p.addLine(to: CGPoint(x: 146, y: 317))
 p.addLine(to: CGPoint(x: 145, y: 313))
 p.addLine(to: CGPoint(x: 143, y: 312))
 p.addLine(to: CGPoint(x: 142, y: 307))
 p.addLine(to: CGPoint(x: 137, y: 299))
 p.addLine(to: CGPoint(x: 130, y: 272))
 p.addLine(to: CGPoint(x: 129, y: 243))
 p.addLine(to: CGPoint(x: 133, y: 229))
 p.addLine(to: CGPoint(x: 140, y: 222))
 p.addLine(to: CGPoint(x: 149, y: 218))
 p.addLine(to: CGPoint(x: 160, y: 218))
 p.addLine(to: CGPoint(x: 169, y: 222))
 p.addLine(to: CGPoint(x: 211, y: 265))
 p.addLine(to: CGPoint(x: 221, y: 268))
 p.addLine(to: CGPoint(x: 228, y: 267))
 p.addLine(to: CGPoint(x: 232, y: 265))
 p.addLine(to: CGPoint(x: 234, y: 262))
 p.addLine(to: CGPoint(x: 236, y: 262))
 p.addLine(to: CGPoint(x: 265, y: 233))
 p.addLine(to: CGPoint(x: 268, y: 226))
 p.addLine(to: CGPoint(x: 268, y: 217))
 p.addLine(to: CGPoint(x: 265, y: 210))
 p.addLine(to: CGPoint(x: 224, y: 169))
 p.addLine(to: CGPoint(x: 220, y: 160))
 p.addLine(to: CGPoint(x: 220, y: 149))
 p.addLine(to: CGPoint(x: 223, y: 141))
 p.addLine(to: CGPoint(x: 226, y: 139))
 p.addLine(to: CGPoint(x: 228, y: 135))
 p.addLine(to: CGPoint(x: 233, y: 133))
 p.addLine(to: CGPoint(x: 234, y: 131))
 p.closeSubpath()
 default: break
 }
 return p.applying(CGAffineTransform(scaleX: rect.width / 512, y: rect.height / 512))
 }
}
private struct ApprovedIcon: View {
 let name: String
 var body: some View {
 ZStack {
 switch name {
 case "Image":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 ApprovedGeometry(name: name, index: 1).stroke(style: StrokeStyle(lineWidth: 1.125, lineCap: .round, lineJoin: .round))
 case "File":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 case "Folder":
 ApprovedGeometry(name: name, index: 0).stroke(style: StrokeStyle(lineWidth: 1.125, lineCap: .round, lineJoin: .round))
 ApprovedGeometry(name: name, index: 1).stroke(style: StrokeStyle(lineWidth: 1.125, lineCap: .round, lineJoin: .round))
 case "ImageAdd":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 case "FileAdd":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 case "FolderAdd":
 ApprovedGeometry(name: name, index: 0).stroke(style: StrokeStyle(lineWidth: 1.125, lineCap: .round, lineJoin: .round))
 ApprovedGeometry(name: name, index: 1).stroke(style: StrokeStyle(lineWidth: 1.125, lineCap: .round, lineJoin: .round))
 ApprovedGeometry(name: name, index: 2).fill(style: FillStyle(eoFill: true))
 case "AddContact":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 case "Refresh":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 case "Settings":
 ApprovedGeometry(name: name, index: 0).fill(style: FillStyle(eoFill: true))
 default: EmptyView()
 }
 }.frame(width: 18, height: 18).accessibilityHidden(true)
 }
}
// END APPROVED VECTOR GEOMETRY

private struct IconHoverStyle: ButtonStyle {
 func makeBody(configuration: Configuration) -> some View { IconHoverBody(configuration: configuration) }
 private struct IconHoverBody: View {
  let configuration: Configuration
  @Environment(\.isEnabled) private var enabled
  @State private var hovered = false
  var body: some View { configuration.label.padding(7).contentShape(RoundedRectangle(cornerRadius: 7)).background(Color.black.opacity(configuration.isPressed ? 0.22 : hovered ? 0.12 : 0)).cornerRadius(7).opacity(enabled ? 1 : 0.35).onHover { hovered=$0 } }
 }
}

private struct OverlayScrollbars: NSViewRepresentable {
 func makeNSView(context: Context) -> NSView { NSView() }
 func updateNSView(_ view: NSView, context: Context) {
  DispatchQueue.main.async { guard let root=view.window?.contentView else{return}; Self.apply(root) }
 }
 private static func apply(_ view: NSView) {
  if let scroll=view as? NSScrollView { scroll.scrollerStyle = .overlay; scroll.autohidesScrollers=true; scroll.verticalScroller?.controlSize = .small; scroll.horizontalScroller?.controlSize = .small }
  for child in view.subviews { apply(child) }
 }
}

#if !LANTRANS_WINDOW_RENDER
private struct MainWindowRegistration: NSViewRepresentable {
 func makeNSView(context:Context)->NSView { NSView() }
 func updateNSView(_ view:NSView,context:Context) { DispatchQueue.main.async {if let window=view.window,let owner=Lifecycle.current {owner.mainWindow=window;window.delegate=owner;window.standardWindowButton(.closeButton)?.target=owner;window.standardWindowButton(.closeButton)?.action=#selector(Lifecycle.closeMainWindow)}} }
}
#endif
private struct MacSettingsView: View {
 @ObservedObject var model:ChatModel
 @Environment(\.dismiss) private var dismiss
 @State private var value:MacPreferences
 @State private var error=""
 @State private var saving=false
 @State private var confirmClear=false
 @State private var showAbout=false
 @State private var selectedTab=0
 init(model:ChatModel) {self.model=model;_value=State(initialValue:model.preferences)}
 var body:some View {
  VStack(spacing:14) {
   Text("LanTrans 设置").font(.title2.bold())
   Picker("设置分类",selection:$selectedTab) {Text("基本").tag(0);Text("通知").tag(1);Text("文件接收").tag(2);Text("其他").tag(3)}.pickerStyle(.segmented).labelsHidden()
   Group {
    if selectedTab==0 { ScrollView { VStack(alignment:.leading,spacing:16) {
     Text("本机设备标识").font(.headline)
     Text(model.localDeviceID).font(.system(.caption,design:.monospaced)).textSelection(.enabled)
     Text("我的显示名称").font(.headline)
     TextField("显示在对方联系人中的名字",text:$value.displayName).textFieldStyle(.roundedBorder)
     Text("这是其他设备联系人列表中看到的名字，不会改变设备标识。").font(.caption).foregroundColor(.secondary)
     Toggle("关闭窗口后隐藏 Dock 图标，收起到菜单栏继续收发",isOn:$value.closeToTray)
    }.padding(20).frame(maxWidth:.infinity,alignment:.leading) } } else if selectedTab==1 {
    ScrollView { VStack(alignment:.leading,spacing:16) {
     Toggle("新消息提醒",isOn:$value.messageNotifications)
     Picker("提醒方式",selection:$value.notificationMode) {Text("系统横幅（不抢焦点）").tag(0);Text("显示会话（新消息另有横幅）").tag(1);Text("横幅与会话同时提醒").tag(2)}
     Toggle("文件传输完成 / 失败提醒",isOn:$value.transferNotifications)
     Toggle("通知中显示消息摘要",isOn:$value.showPreview)
     Toggle("播放系统提示音",isOn:$value.playSound)
     Text("通知是否显示取决于 macOS 通知权限与专注模式；不显示摘要时不在横幅中透露消息内容。").font(.caption).foregroundColor(.secondary)
     Button("允许系统通知…") { UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound]) {granted,problem in DispatchQueue.main.async {error=problem?.localizedDescription ?? (granted ? "通知已允许" : "请在系统设置 → 通知中允许 LanTrans")}} }
    }.padding(20).frame(maxWidth:.infinity,alignment:.leading) } } else if selectedTab==2 {
    ScrollView { VStack(alignment:.leading,spacing:16) {
     Text("默认保存目录").font(.headline)
     HStack {TextField("保存目录",text:$value.receiveDirectory).textFieldStyle(.roundedBorder);Button("选择…") {let panel=NSOpenPanel();panel.canChooseFiles=false;panel.canChooseDirectories=true;panel.canCreateDirectories=true;panel.begin {if $0 == .OK,let url=panel.url {value.receiveDirectory=url.path}}}}
     Toggle("每次接收时选择保存目录",isOn:$value.askDirectory)
     Text("附件始终手动接收，不覆盖同名项目，不自动打开。图片预览支持 PNG / JPEG / GIF / BMP，最多 50 MiB；普通文件与目录沿用当前传输限制。").font(.caption).foregroundColor(.secondary)
     Text("已信任设备的图片消息会自动缓存：PNG / JPEG / GIF / BMP，单张最多 50 MiB，缓存总量 256 MiB；普通文件与目录仍需手动保存。缩略图内存最多 16 张 / 16 MiB。").font(.caption).foregroundColor(.secondary)
     Button("打开默认接收目录") {do {try FileManager.default.createDirectory(atPath:value.receiveDirectory,withIntermediateDirectories:true);NSWorkspace.shared.open(URL(fileURLWithPath:value.receiveDirectory))}catch {self.error=error.localizedDescription}}
     Button("打开 macOS 网络设置…") {NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.Network-Settings.extension")!)}
     Text("局域网收发使用 TCP / UDP 2425。Mac 不自动改防火墙；请在系统设置检查局域网权限和网络隔离。").font(.caption).foregroundColor(.secondary)
    }.padding(20).frame(maxWidth:.infinity,alignment:.leading) } } else {
    ScrollView { VStack(alignment:.leading,spacing:16) {
     Button("清空当前聊天记录…") {confirmClear=true}
     Text("清空当前联系人的本地聊天记录，不删除接收文件，不取消活动传输与待发送附件。").font(.caption).foregroundColor(.secondary)
     Button("关于与开源许可") {showAbout=true}
     Button("退出 LanTrans") {NSApplication.shared.terminate(nil)}
     Button("传输诊断") {dismiss();DispatchQueue.main.asyncAfter(deadline:.now()+0.3){model.loadDiagnostics();model.showDiagnostics=true}}
    }.padding(20).frame(maxWidth:.infinity,alignment:.leading) } }
   }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(nsColor:.controlBackgroundColor)).cornerRadius(8)
   if !error.isEmpty {Text(error).font(.caption).foregroundColor(.orange)}
   HStack {Spacer();Button("取消") {dismiss()};Button("保存设置") {saving=true;model.savePreferences(value) {message in saving=false;if let message {error=message}else{dismiss()}}}.buttonStyle(.borderedProminent).disabled(saving)}
  }.padding(20).frame(width:560,height:490).background(OverlayScrollbars())
  .alert("清空当前聊天记录？",isPresented:$confirmClear) {Button("取消",role:.cancel){};Button("清空",role:.destructive){model.clearLocalConversation()}} message:{Text("已接收文件和活动传输将保留。")}
  .sheet(isPresented:$showAbout) { VStack(alignment:.leading,spacing:14) {Text("LanTrans Ver. \(Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "0.4.2")").font(.title2);Text("基于开源 IP Messenger 内核");ScrollView {Text((try? String(contentsOf:Bundle.main.resourceURL!.appendingPathComponent("IPMessenger-Notice.txt"),encoding:.utf8)) ?? "IP Messenger 使用 BSD 许可；完整源代码与声明随应用附带。").font(.caption).textSelection(.enabled)};Button("关闭"){showAbout=false}}.padding(24).frame(width:500,height:360) }
 }
}

private struct InboxConversation:View {
    @ObservedObject var inbox:BackgroundInbox
    let preferences:MacPreferences
    let entry:ConversationEntry
    var online = true
    @Environment(\.colorScheme) private var scheme
    var body:some View {
        switch entry {
        case .inboxMessage(let message):
            HStack {VStack(alignment:.leading,spacing:5) {
                Text(message.text).textSelection(.enabled).padding(.horizontal,12).padding(.vertical,10).background(fill).cornerRadius(10)
                HStack(spacing:5) {Text("已收到");Text("·");Text(message.date,style:.time)}.font(.caption2).foregroundColor(.secondary)
            };Spacer(minLength:65)}
        case .inboxFile(let item):
            HStack {
                if item.card.outgoing {Spacer(minLength:65)}
                VStack(alignment:.leading,spacing:5) {
                VStack(alignment:.leading,spacing:8) {
                    HStack {ApprovedIcon(name:item.card.iconName);Text(item.card.name).font(.headline).lineLimit(2);Spacer(minLength:10)
                        if item.card.active && online {Button("取消") {inbox.cancel(item)}.controlSize(.small)}
                    }
                    Text((!online && item.card.active ? "对方已离线，无法继续传输" : item.card.label)+" · "+item.card.capacityDetail).font(.caption)
                    if item.card.active {HStack {ProgressView(value:item.card.total>0 ? Double(item.card.completed)/Double(item.card.total) : 0);Text(item.card.percentLabel ?? "").font(.caption.monospacedDigit())}}
                    if let thumbnail=item.preview {Image(nsImage:NSImage(cgImage:thumbnail.image,size:.zero)).resizable().scaledToFit().frame(maxWidth:180,maxHeight:160)}
                    if !item.note.isEmpty {Text(item.note).font(.caption).foregroundColor(.secondary)}
                    if item.card.state==2 && online {
                        Button(item.card.directory ? "保存文件夹…" : "保存文件…") {save(item)}
                        if !preferences.askDirectory {Button("选择其他位置…") {save(item,choose:true)}}
                    }
                    if item.card.state==5,let url=item.savedURL {
                        if FileManager.default.fileExists(atPath:url.path) {Button("在访达中显示") {NSWorkspace.shared.activateFileViewerSelecting([url])}}
                        else {Text("本地文件已被移除").font(.caption).foregroundColor(.secondary)}
                    }
                }.padding(12).frame(maxWidth:420,alignment:.leading).background(fill).cornerRadius(10)
                HStack(spacing:5) {Text(item.card.label);Text("·");Text(item.card.date,style:.time)}.font(.caption2).foregroundColor(.secondary)
                }
                if !item.card.outgoing {Spacer(minLength:65)}
            }
        default:EmptyView()
        }
    }
    private var fill:Color {scheme == .dark ? Color(red:24/255,green:62/255,blue:118/255) : Color(red:232/255,green:243/255,blue:254/255)}
    private func save(_ item:InboxAttachment,choose:Bool=false) {
        if !preferences.askDirectory && !choose {inbox.save(item,to:URL(fileURLWithPath:preferences.receiveDirectory).appendingPathComponent(item.card.name));return}
        let panel=NSSavePanel();panel.directoryURL=URL(fileURLWithPath:preferences.receiveDirectory);panel.nameFieldStringValue=item.card.name;panel.message="选择未存在的新位置；不会覆盖已有文件。"
        panel.begin {if $0 == .OK,let url=panel.url {inbox.save(item,to:url)}}
    }
}
