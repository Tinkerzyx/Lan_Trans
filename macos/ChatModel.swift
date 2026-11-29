import Foundation
import Combine

struct Contact: Identifiable { let id: String; var name: String }
struct ChatMessage: Identifiable {
    let id: String
    let generation: UInt64
    let packet: UInt32
    let outgoing: Bool
    let text: String
    let date: Date
    var delivery: String
}
struct TrustOffer: Identifiable {
    let generation: UInt64
    let fingerprint: String
    let peer: String
    var id: UInt64 { generation }
}
@MainActor final class ChatModel: ObservableObject {
    @Published var ip = ""
    @Published var draft = ""
    @Published var contact: Contact?
    @Published var messages: [ChatMessage] = []
    @Published var status = "未连接"
    @Published var active = false
    @Published var ready = false
    @Published var error: String?
    @Published var trustOffer: TrustOffer?
    @Published var diagnostics = ""
    @Published var showDiagnostics = false
    private(set) var generation: UInt64 = 0
    private var disconnecting = false
    private var closed = false
    private var outstandingTrust: TrustOffer?
    private var quitCompletion: (() -> Void)?
    private var pendingRequests: [UInt64: String] = [:]
    private let client: SessionClient
    init(client: SessionClient = SessionTransport()) {
        self.client = client
        client.onEvent = { [weak self] event in self?.apply(event) }
    }
    var draftBytes: Int { draft.utf8.count }
    var canSend: Bool { ready && !disconnecting && draftBytes <= 16384 && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !draft.contains("\0") }
    func connect() {
        guard !active, !closed else { return }
        generation = 0; error = nil; status = "正在准备连接…"; active = true; ready = false; disconnecting = false
        let ip = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        client.connect(ip) { [weak self] gen, result in
            guard let self, !self.closed else { return }
            if result == 0 { self.generation = gen; if self.disconnecting { self.client.disconnect(gen) } }
            else { self.active = false; self.status = "连接未开始"; self.error = "无法开始连接，请检查 IPv4 地址及用户缓存目录是否可写。" }
        }
    }
    func disconnect() {
        guard active else { return }
        disconnecting = true; ready = false; trustOffer = nil; outstandingTrust = nil; status = "正在断开…"
        client.disconnect(generation)
    }
    func confirm(_ offer: TrustOffer, accept: Bool) {
        guard active, !disconnecting, generation == offer.generation, outstandingTrust?.id == offer.id else { return }
        trustOffer = nil; outstandingTrust = nil; client.trust(offer.generation, accept: accept)
    }
    func send() {
        guard canSend else { return }
        let text = draft, gen = generation
        client.send(text, generation: gen) { [weak self] request, result in
            guard let self, self.generation == gen else { return }
            if result == 0 { self.pendingRequests[request] = text }
            else { self.error = "消息未发送，请检查连接状态后重试。草稿已保留。" }
        }
    }
    func apply(_ e: SessionEvent) {
        guard !closed, e.generation == generation, generation != 0 else { return }
        if disconnecting && e.kind != 10 { return }
        switch e.kind {
        case 1:
            status = ["正在准备本机身份…", "正在准备密钥…", "正在打开连接…", "正在寻找设备…", "正在交换公钥…", "等待核对公钥", "已连接", "正在断开…"].indices.contains(Int(e.phase)) ? ["正在准备本机身份…", "正在准备密钥…", "正在打开连接…", "正在寻找设备…", "正在交换公钥…", "等待核对公钥", "已连接", "正在断开…"][Int(e.phase)] : "正在连接…"
        case 2:
            if let previous = contact, previous.id != e.peerID { messages.removeAll(); pendingRequests.removeAll() }
            contact = Contact(id: e.peerID, name: e.name.isEmpty ? "未命名设备" : e.name)
        case 3: ready = false; status = "等待核对公钥"; trustOffer = TrustOffer(generation: e.generation, fingerprint: e.text, peer: contact?.name ?? "指定设备"); outstandingTrust = trustOffer
        case 4: ready = true; status = "已连接"; error = nil
        case 5:
            append(ChatMessage(id: "\(e.generation)-out-\(e.packet)", generation: e.generation, packet: e.packet, outgoing: true, text: e.text, date: Date(), delivery: "待发"))
            if draft == pendingRequests[e.request] { draft = "" }
            pendingRequests[e.request] = nil
        case 6: append(ChatMessage(id: "\(e.generation)-in-\(e.packet)", generation: e.generation, packet: e.packet, outgoing: false, text: e.text, date: Date(), delivery: ""))
        case 7, 8:
            if let index = messages.firstIndex(where: { $0.generation == e.generation && $0.packet == e.packet && $0.outgoing }) { messages[index].delivery = e.kind == 7 ? "送达" : "超时未送达"; if e.kind == 8 && draft.isEmpty { draft = messages[index].text } }
        case 9: error = "消息未发送，请稍后重试。草稿已保留。"; pendingRequests[e.request] = nil
        case 10:
            active = false; ready = false; disconnecting = false; trustOffer = nil; outstandingTrust = nil; status = "已断开"
            for i in messages.indices where messages[i].generation == e.generation && messages[i].delivery == "待发" { messages[i].delivery = "未确认送达" }
            pendingRequests.removeAll()
            if e.exitCode == 1 { status = "连接失败"; error = friendly(e.text) }
            if e.text == "trust_declined" { status = "已拒绝公钥，未建立聊天" }
            if quitCompletion != nil { finishQuit() }
        default: break
        }
    }
    private func append(_ message: ChatMessage) {
        guard !messages.contains(where: { $0.id == message.id }) else { return }
        messages.append(message)
        var count = messages.reduce(0) { $0 + $1.text.utf8.count }
        while messages.count > 500 || count > 8 * 1024 * 1024 { count -= messages.removeFirst().text.utf8.count }
    }
    private func friendly(_ code: String) -> String {
        if code == "socket_bind_failed" { return "通信端口正被使用，请退出旧的 LanTrans 终端探针后重试。" }
        if code.contains("pinned") || code.contains("storage") { return "密钥或信任记录无法通过检查。请保留诊断交给 Agent；不要删除密钥或盲目接受新指纹。" }
        if code == "report_write_failed" { return "无法保存诊断，请检查用户缓存目录是否可写。" }
        if code == "input_ipv4_invalid" { return "请输入 Windows Wi-Fi／以太网的有效 IPv4 地址。" }
        return "连接未能继续，请检查对端是否运行、网络是否相同，再查看诊断详情。"
    }
    func loadDiagnostics() { client.report { [weak self] text in self?.diagnostics = text } }
    func prepareToQuit(_ completion: @escaping () -> Void) {
        guard quitCompletion == nil else { return }
        quitCompletion = completion
        if active {
            disconnect()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.finishQuit() }
        } else { finishQuit() }
    }
    private func finishQuit() {
        guard let completion = quitCompletion else { return }
        quitCompletion = nil; shutdown(); completion()
    }
    func shutdown() { closed = true; active = false; ready = false; generation = 0; trustOffer = nil; outstandingTrust = nil; client.close() }
}
