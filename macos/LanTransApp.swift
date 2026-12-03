import SwiftUI
import AppKit
import UniformTypeIdentifiers

#if !LANTRANS_WINDOW_RENDER
@MainActor final class Lifecycle: NSObject, NSApplicationDelegate {
    weak var model: ChatModel?
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        DispatchQueue.main.async { model.prepareToQuit { sender.reply(toApplicationShouldTerminate: true) } }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification: Notification) { model?.shutdown() }
}
@main struct LanTransApp: App {
    @NSApplicationDelegateAdaptor(Lifecycle.self) var lifecycle
    @StateObject private var model = ChatModel()
    private var title: String { "LanTrans Ver. " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown") }
    var body: some Scene {
        WindowGroup(title) {
            ChatWindow(model: model)
                .frame(minWidth: 840, minHeight: 560)
                .onAppear {
                    lifecycle.model = model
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
    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 7) {
                    Image(nsImage: NSImage(named: NSImage.applicationIconName) ?? NSImage()).resizable().frame(width: 28, height: 28)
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
                    HStack {
                        Text("联系人").font(.headline)
                        Spacer()
                        Button { manualAddress = ""; showManualAddress = true } label: { Image(systemName: "plus") }
                            .buttonStyle(.borderless).help("通过 IP 手动添加联系人")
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
                ScrollView { VStack(alignment: .leading, spacing: 8) { ForEach(model.discoveredContacts) { row in
                    Button { model.selectContact(row) } label: {
                        HStack(spacing: 8) {
                            Circle().fill(row.online ? (row.away ? Color.orange : Color.green) : Color.secondary).frame(width: 7, height: 7)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name.isEmpty ? "未命名设备" : row.name).font(.callout)
                                Text(row.online ? (row.away ? "离开" : "在线") : "离线").font(.caption2).foregroundColor(.secondary)
                            }
                            Spacer(minLength: 0)
                        }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .background(model.contact?.id == row.id ? Color.accentColor.opacity(0.08) : Color.clear).cornerRadius(8)
                    }.buttonStyle(.plain).disabled(!row.online || !model.canSelectContact).accessibilityIdentifier("contact-" + row.id)
                } } }.frame(maxHeight: .infinity)
#endif
                Spacer()
                Text("本次窗口内保留 · 最多 500 条").font(.caption).foregroundColor(.secondary)
            }.padding(22).frame(width: 212.5).background(Color(nsColor: .windowBackgroundColor))
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) { Text(model.contact?.name ?? "开始一段局域网对话").font(.title3.bold()); Text(model.ready ? "加密连接 · 送达表示传输确认" : "从左侧选择联系人开始对话").font(.caption).foregroundColor(.secondary) }
                    Spacer()
                    if model.ready { Image(systemName: "lock.shield").foregroundColor(.green) }
                }.padding(20)
                Divider()
                if let error = model.error { HStack(alignment: .top) { Image(systemName: "exclamationmark.triangle"); Text(error).font(.callout).textSelection(.enabled); Spacer() }.foregroundColor(.orange).padding(14).background(Color.orange.opacity(0.08)) }
                if model.messages.isEmpty && model.files.isEmpty {
                    VStack(spacing: 14) { Image(systemName: "bubble.left.and.bubble.right").font(.system(size: 42, weight: .light)).foregroundColor(.secondary); Text(model.ready ? "连接已就绪，可以发送消息" : "让两台电脑在同一局域网相遇").font(.headline); Text("连接时自动交换并校验密钥。\n消息与草稿不会写入诊断报告。").font(.callout).multilineTextAlignment(.center).foregroundColor(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 16) { ForEach(model.messages) { message in
                                HStack { if message.outgoing { Spacer(minLength: 65) }
                                    VStack(alignment: message.outgoing ? .trailing : .leading, spacing: 5) {
                                        Text(message.text).textSelection(.enabled).padding(.horizontal, 12).padding(.vertical, 10)
                                            .foregroundColor(bubbleText).background(bubbleFill(message.outgoing))
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(bubbleBorder(message.outgoing), lineWidth: 1))
                                        HStack(spacing: 7) { Text(message.date, style: .time); if !message.delivery.isEmpty { Text(message.delivery) } }.font(.caption2).foregroundColor(.secondary)
                                    }
                                    if !message.outgoing { Spacer(minLength: 65) }
                                }.id(message.id)
                            }
                                ForEach(model.files) { file in
                                    HStack {
                                    if file.outgoing { Spacer(minLength: 65) }
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                                            Label(file.name, systemImage: file.image ? "photo" : "doc").font(.headline).foregroundColor(bubbleText).textSelection(.enabled).lineLimit(2)
                                            if file.active && file.state != 2 && model.ready {
                                                Spacer(minLength: 8)
                                                Button("取消") { model.fileAction(3, card: file) }.buttonStyle(.bordered).controlSize(.small).font(.caption).tint(bubbleText).help("取消本次传输")
                                            }
                                        }
                                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                                            Text(file.label)
                                            Text("·")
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
                                    if !file.outgoing { Spacer(minLength: 65) }
                                    }.frame(maxWidth: .infinity, alignment: file.outgoing ? .trailing : .leading).id("file-\(file.id)")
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
                                            Image(systemName: item.directory ? "folder" : "doc").foregroundColor(.accentColor)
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
                    HStack { Button("选择文件…") { chooseFile() }.disabled(!model.canOfferFile); Button("选择文件夹…") { chooseDirectory() }.disabled(!model.canOfferDirectory); Button("发送图片…") { chooseImage() }.disabled(!model.canOfferImage); Text(model.draftBytes > 16384 ? "超过 16 KiB，请缩短内容后发送" : "Enter 发送 · Ctrl＋Enter 换行").font(.caption).foregroundColor(model.draftBytes > 16384 ? .orange : .secondary); Spacer(); Button("发送") { model.sendComposition() }.buttonStyle(.borderedProminent).disabled(!model.canSendComposition).accessibilityIdentifier("send") }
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
        .background(InitialWindowFocus())
        .sheet(item: $model.trustOffer) { offer in TrustDialog(offer: offer) { accept in model.confirm(offer, accept: accept) }.onDisappear { model.confirm(offer, accept: false) } }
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
        let panel = NSSavePanel(); panel.nameFieldStringValue = file.name; panel.message = file.directory ? "请选择未存在的新文件夹名；LanTrans 不覆盖现存目录。" : "请选择未存在的新文件名；LanTrans 不覆盖现存文件。"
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
            Label("核对首次连接的公钥", systemImage: "lock.shield").font(.title2.bold())
            Text("设备：\(offer.peer)")
            Text("在 Windows 双击 Start-Windows-Gui-Test.cmd，将完整 64 字符指纹与下面逐一比对。一致后才接受；首次使用信任不等于已认证硬件身份。").foregroundColor(.secondary)
            Text(offer.fingerprint).font(.system(.body, design: .monospaced)).textSelection(.enabled).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Color(nsColor: .controlBackgroundColor)).cornerRadius(8)
            HStack { Button("复制指纹") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(offer.fingerprint, forType: .string) }; Spacer(); Button("拒绝") { answer(false) }.keyboardShortcut(.cancelAction); Button("核对一致并接受") { answer(true) }.accessibilityIdentifier("accept-trust") }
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
