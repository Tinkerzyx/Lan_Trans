import SwiftUI
import AppKit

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
#if LANTRANS_GUI_TEST
                    if ProcessInfo.processInfo.arguments.contains("--test-light") || Bundle.main.object(forInfoDictionaryKey: "LanTransTestAppearance") as? String == "light" { NSApplication.shared.appearance = NSAppearance(named: .aqua) }
#endif
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}
struct ChatWindow: View {
    @ObservedObject var model: ChatModel
    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    Image(nsImage: NSImage(named: NSImage.applicationIconName) ?? NSImage()).resizable().frame(width: 38, height: 38)
                    VStack(alignment: .leading) { Text("LanTrans").font(.title2.bold()); Text("局域网加密聊天").font(.caption).foregroundColor(.secondary) }
                }
                Divider()
                Text("连接设备").font(.headline)
                Text("填写 Windows 的 Wi-Fi 或以太网 IPv4 地址。").font(.callout).foregroundColor(.secondary)
                TextField("例如 192.168.1.10", text: $model.ip).textFieldStyle(.roundedBorder).disabled(model.active).accessibilityIdentifier("target-ip")
                HStack {
                    Button("连接") { model.connect() }.disabled(model.active || model.ip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("connect")
                    Button("断开") { model.disconnect() }.disabled(!model.active).accessibilityIdentifier("disconnect")
                }
                HStack { Circle().fill(model.ready ? Color.green : model.active ? Color.orange : Color.secondary).frame(width: 7, height: 7); Text(model.status).font(.callout) }
                Divider()
                Text("当前设备").font(.caption).foregroundColor(.secondary)
                if let contact = model.contact {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "desktopcomputer").font(.title2).foregroundColor(.accentColor)
                        VStack(alignment: .leading, spacing: 4) { Text(contact.name).font(.headline); Text(model.ready ? "已连接" : "离线或连接中").font(.caption).foregroundColor(.secondary) }
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.accentColor.opacity(0.08)).cornerRadius(10)
                } else { Text("连接后显示实际发现的设备").font(.callout).foregroundColor(.secondary) }
                Spacer()
                Button("诊断详情…") { model.loadDiagnostics(); model.showDiagnostics = true }.buttonStyle(.plain).foregroundColor(.secondary)
                Text("本次窗口内保留 · 最多 500 条").font(.caption).foregroundColor(.secondary)
            }.padding(22).frame(minWidth: 220, idealWidth: 260, maxWidth: 300).background(Color(nsColor: .windowBackgroundColor))
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) { Text(model.contact?.name ?? "开始一段局域网对话").font(.title3.bold()); Text(model.ready ? "加密连接 · 送达表示传输确认" : "从左侧添加设备并核对首次公钥").font(.caption).foregroundColor(.secondary) }
                    Spacer()
                    if model.ready { Image(systemName: "lock.shield").foregroundColor(.green) }
                }.padding(20)
                Divider()
                if let error = model.error { HStack(alignment: .top) { Image(systemName: "exclamationmark.triangle"); Text(error).font(.callout).textSelection(.enabled); Spacer() }.foregroundColor(.orange).padding(14).background(Color.orange.opacity(0.08)) }
                if model.messages.isEmpty {
                    VStack(spacing: 14) { Image(systemName: "bubble.left.and.bubble.right").font(.system(size: 42, weight: .light)).foregroundColor(.secondary); Text(model.ready ? "连接已就绪，可以发送消息" : "让两台电脑在同一局域网相遇").font(.headline); Text("首次连接需核对 Windows 显示的完整公钥指纹。\n消息与草稿不会写入诊断报告。").font(.callout).multilineTextAlignment(.center).foregroundColor(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 16) { ForEach(model.messages) { message in
                                HStack { if message.outgoing { Spacer(minLength: 65) }
                                    VStack(alignment: message.outgoing ? .trailing : .leading, spacing: 5) {
                                        Text(message.text).textSelection(.enabled).padding(12).foregroundColor(message.outgoing ? .white : .primary).background(message.outgoing ? Color.accentColor : Color(nsColor: .controlBackgroundColor)).cornerRadius(12)
                                        HStack(spacing: 7) { Text(message.date, style: .time); if !message.delivery.isEmpty { Text(message.delivery) } }.font(.caption2).foregroundColor(.secondary)
                                    }
                                    if !message.outgoing { Spacer(minLength: 65) }
                                }.id(message.id)
                            } }.padding(20)
                        }.onChange(of: model.messages.count) { _ in if let id = model.messages.last?.id { proxy.scrollTo(id, anchor: .bottom) } }
                    }
                }
                Divider()
                VStack(spacing: 10) {
                    TextEditor(text: $model.draft).font(.body).frame(minHeight: 64, maxHeight: 120).padding(5).background(Color(nsColor: .textBackgroundColor)).overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.secondary.opacity(0.2))).accessibilityIdentifier("message-draft")
                    HStack { Text(model.draftBytes > 16384 ? "超过 16 KiB，请缩短内容后发送" : "回车换行 · 点击发送").font(.caption).foregroundColor(model.draftBytes > 16384 ? .orange : .secondary); Spacer(); Button("发送") { model.send() }.buttonStyle(.borderedProminent).disabled(!model.canSend).accessibilityIdentifier("send") }
                }.padding(16)
            }.frame(minWidth: 520).background(Color(nsColor: .textBackgroundColor))
        }
        .sheet(item: $model.trustOffer) { offer in TrustDialog(offer: offer) { accept in model.confirm(offer, accept: accept) }.onDisappear { model.confirm(offer, accept: false) } }
        .sheet(isPresented: $model.showDiagnostics) { VStack(alignment: .leading, spacing: 14) { Text("诊断详情").font(.title2.bold()); Text("仅包含阶段和计数，不含身份、公钥或消息正文。").foregroundColor(.secondary); ScrollView { Text(model.diagnostics).font(.system(.caption, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }; HStack { Button("导出脱敏报告…") { exportReport() }; Spacer(); Button("关闭") { model.showDiagnostics = false } } }.padding(24).frame(width: 620, height: 470) }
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
            Text("在 Windows 运行 Start-Windows-Chat-Test.cmd，将完整 64 字符指纹与下面逐一比对。一致后才接受；首次使用信任不等于已认证硬件身份。").foregroundColor(.secondary)
            Text(offer.fingerprint).font(.system(.body, design: .monospaced)).textSelection(.enabled).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Color(nsColor: .controlBackgroundColor)).cornerRadius(8)
            HStack { Button("复制指纹") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(offer.fingerprint, forType: .string) }; Spacer(); Button("拒绝") { answer(false) }.keyboardShortcut(.cancelAction); Button("核对一致并接受") { answer(true) }.accessibilityIdentifier("accept-trust") }
        }.padding(26).frame(width: 560).fixedSize(horizontal: false, vertical: true)
    }
}
