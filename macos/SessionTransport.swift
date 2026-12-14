import Foundation

struct MacPreferences: Codable, Equatable {
    var displayName = "LanTrans Mac"
    var closeToTray = true
    var messageNotifications = true
    var notificationMode = 0
    var transferNotifications = true
    var showPreview = false
    var playSound = false
    var askDirectory = true
    var receiveDirectory = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!.appendingPathComponent("LanTrans").path
    static let key = "LanTrans.Preferences.v1"
    static func load(_ defaults: UserDefaults = .standard) -> Self {
        guard let data=defaults.data(forKey:key),let value=try? JSONDecoder().decode(Self.self,from:data) else{return Self()};return value.validationError == nil ? value : Self()
    }
    // Match Windows NotifyPeer: mode 1 still banners new chat messages,
    // but transfer notices only reveal the conversation.
    func notificationDecision(transfer: Bool) -> (showConversation: Bool, requestBanner: Bool) {
        guard transfer ? transferNotifications : messageNotifications else { return (false, false) }
        switch notificationMode {
        case 0: return (false, true)
        case 1: return (true, !transfer)
        case 2: return (true, true)
        default: return (false, false)
        }
    }
    var validationError: String? {
        let name=displayName.trimmingCharacters(in:.whitespacesAndNewlines)
        if name.isEmpty || name.utf8.count>79 || name.unicodeScalars.contains(where:CharacterSet.controlCharacters.contains) {return "显示名称不能为空、含控制字符或超过 79 个 UTF-8 字节。"}
        if !receiveDirectory.hasPrefix("/") {return "请选择绝对路径作为保存目录。"}
        if !(0...2).contains(notificationMode) {return "提醒方式无效。"}
        return nil
    }
}


struct TrustBinding: Equatable {
    let peer: String
    let ticket: UInt64
    let fingerprint: String
    let address: [UInt8]
    let port: UInt16
    var background = false
}
struct TrustOffer: Identifiable {
    let generation: UInt64
    let fingerprint: String
    let peer: String
    var binding: TrustBinding? = nil
    var id: String { "\(generation):\(binding?.peer ?? peer):\(binding?.ticket ?? 0):\(fingerprint)" }
}
struct PresenceContact: Identifiable, Equatable {
    let id: String
    let name: String
    let online: Bool
    let away: Bool
    var address: String = ""
    var port: UInt16 = 2425
}
// Local UI action identity, distinct from the on-wire protocol.
struct FileBinding: Equatable {
    let generation: UInt64
    let nativeGeneration: UInt64
    let peer: String
    let transfer: UInt64
    var context: UInt64 = 0
}
struct FileSourceBinding: Equatable {
    let generation: UInt64
    let nativeGeneration: UInt64
    let peer: String
    var context: UInt64 = 0
}
struct SessionEvent {
    var fileSourceBinding: FileSourceBinding? = nil
    var fileBinding: FileBinding? = nil
    var trustBinding: TrustBinding? = nil
    var contacts: [PresenceContact] = []
    var generation: UInt64
    var kind: UInt32
    var packet: UInt32 = 0
    var request: UInt64 = 0
    var phase: UInt32 = 0
    var exitCode: Int32 = 0
    var text: String = ""
    var peerID: String = ""
    var name: String = ""
    var transfer: UInt64 = 0
    var total: UInt64 = 0
    var completed: UInt64 = 0
    var fileState: UInt32 = 0
    var direction: UInt32 = 0
    var attribute: UInt32 = 0
}
protocol SessionClient: AnyObject {
    var onEvent: ((SessionEvent) -> Void)? { get set }
    var onInboxEvent: ((SessionEvent) -> Void)? { get set }
    var supportsBackgroundReceive: Bool { get }
    func inboxFile(_ operation: UInt32, binding: FileBinding, path: String?, completion: @escaping (Int32) -> Void)
    var reportURL: URL { get }
    var supportsTextSend: Bool { get }
    var supportsImageSend: Bool { get }
    var supportsDirectorySend: Bool { get }
    var requiresBoundFileSource: Bool { get }
    var supportsDiscovery: Bool { get }
    func localIdentity(completion: @escaping (String) -> Void)
    func setDisplayName(_ name: String, completion: @escaping (Int32) -> Void)
    func refreshContacts(completion: @escaping (Int32) -> Void)
    func setVisible(_ visible: Bool, completion: @escaping (Int32) -> Void)
    func browse(completion: @escaping (UInt64, Int32) -> Void)
    func connectContact(_ contact: PresenceContact, completion: @escaping (UInt64, Int32) -> Void)
    func offerImage(_ path: String, binding: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void)
    func offerFile(_ path: String, binding: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void)
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void)
    func disconnect(_ generation: UInt64)
    func trust(_ offer: TrustOffer, accept: Bool)
    func trust(_ generation: UInt64, accept: Bool)
    func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void)
    func file(_ operation: UInt32, transfer: UInt64, path: String?, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void)
    func file(_ operation: UInt32, binding: FileBinding, path: String?, completion: @escaping (UInt64, Int32) -> Void)
    func report(_ completion: @escaping (String) -> Void)
    func close()
}
extension SessionClient {
    var supportsBackgroundReceive: Bool {false}
    var onInboxEvent: ((SessionEvent) -> Void)? {get {nil} set {}}
    func inboxFile(_ operation:UInt32,binding:FileBinding,path:String?,completion:@escaping(Int32)->Void) {completion(5)}
    func localIdentity(completion: @escaping (String) -> Void) { completion("") }
    func setDisplayName(_ name: String, completion: @escaping (Int32) -> Void) { completion(5) }
    func refreshContacts(completion: @escaping (Int32) -> Void) { completion(5) }
    func setVisible(_ visible: Bool, completion: @escaping (Int32) -> Void) { completion(5) }
    var supportsDiscovery: Bool { false }
    func browse(completion: @escaping (UInt64, Int32) -> Void) { completion(0, 5) }
    func connectContact(_ contact: PresenceContact, completion: @escaping (UInt64, Int32) -> Void) { completion(0, 5) }
    var requiresBoundFileSource: Bool { false }
    func offerImage(_ path: String, binding: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void) { completion(0, 5) }
    func offerFile(_ path: String, binding: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void) { completion(0, 5) }
    // Bound original-core actions must be explicitly implemented, never downgraded.
    func file(_ operation: UInt32, binding: FileBinding, path: String?, completion: @escaping (UInt64, Int32) -> Void) { completion(0, 5) }
    func trust(_ offer: TrustOffer, accept: Bool) { trust(offer.generation, accept: accept) }
    var supportsTextSend: Bool { true }
    var supportsImageSend: Bool { true }
    var supportsDirectorySend: Bool { false }
    func file(_ operation: UInt32, transfer: UInt64, path: String?, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) { completion(0, 1) }
}
#if !LANTRANS_ORIGINAL_CORE
final class SessionTransport: SessionClient {
    var onEvent: ((SessionEvent) -> Void)?
    let reportURL: URL
    private let io = DispatchQueue(label: "LanTrans.session.bridge")
    private var handle: OpaquePointer?
    private var timer: DispatchSourceTimer?
    init() {
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        reportURL = cache.appendingPathComponent("LanTrans/Chat/\(UUID().uuidString)/report.txt")
        let timer = DispatchSource.makeTimerSource(queue: io)
        timer.schedule(deadline: .now(), repeating: .milliseconds(30))
        timer.setEventHandler { [weak self] in self?.drain() }
        self.timer = timer
        timer.resume()
    }
    private func create() -> Int32 {
        if handle != nil { return 0 }
        do { try FileManager.default.createDirectory(at: reportURL.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }
        catch { return 6 }
        let path = Array(reportURL.path.utf8), name = Array("LanTrans Mac".utf8)
        return path.withUnsafeBufferPointer { p in
#if LANTRANS_GUI_TEST
            let args = ProcessInfo.processInfo.arguments
            let fixture = Bundle.main.url(forResource: "SessionTestConfig", withExtension: "plist").flatMap { NSDictionary(contentsOf: $0) } as? [String: String] ?? [:]
            func arg(_ key: String) -> String? { if let i = args.firstIndex(of: key), i + 1 < args.count { return args[i + 1] }; return fixture[key] }
            if let store = arg("--test-store"), let bind = UInt16(arg("--test-bind") ?? ""), let target = UInt16(arg("--test-target") ?? "") {
                let bytes = Array(store.utf8), token = Array(("LT3-" + String(repeating: "a", count: 64)).utf8)
                return bytes.withUnsafeBufferPointer { s in token.withUnsafeBufferPointer { t in
                    LT_MSTestCreate(p.baseAddress, UInt32(p.count), s.baseAddress, UInt32(s.count), t.baseAddress, UInt32(t.count), bind, target, 0, &handle)
                } }
            }
            return 1
#else
            return name.withUnsafeBufferPointer { n in LT_MSCreate(p.baseAddress, UInt32(p.count), n.baseAddress, UInt32(n.count), &handle) }
#endif
        }
    }
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) {
        let bytes = Array(ip.utf8)
        io.async { [self] in
            let setup = create()
            var generation: UInt64 = 0
            let result: Int32 = setup == 0 ? bytes.withUnsafeBufferPointer { p in LT_MSConnect(handle, p.baseAddress, UInt32(p.count), &generation) } : setup
            DispatchQueue.main.async { completion(generation, result) }
        }
    }
    func disconnect(_ generation: UInt64) { io.async { [self] in if let h = handle { LT_MSDisconnect(h, generation, 0) } } }
    func trust(_ generation: UInt64, accept: Bool) { io.async { [self] in if let h = handle { LT_MSTrust(h, generation, accept ? 1 : 0) } } }
    func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) {
        let bytes = Array(text.utf8)
        io.async { [self] in
            var request: UInt64 = 0
            let result: Int32 = bytes.withUnsafeBufferPointer { p in LT_MSSend(handle, generation, p.baseAddress, UInt32(p.count), &request) }
            DispatchQueue.main.async { completion(request, result) }
        }
    }
    func file(_ operation: UInt32, transfer: UInt64, path: String?, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) {
        let bytes = path.map { Array($0.utf8) } ?? []
        io.async { [self] in
            var request: UInt64 = 0
            let result = bytes.withUnsafeBufferPointer { p in LT_MSFile(handle, generation, operation, transfer, bytes.isEmpty ? nil : p.baseAddress, UInt32(bytes.count), &request) }
            DispatchQueue.main.async { completion(request, result) }
        }
    }
    private func drain() {
        guard let h = handle else { return }
        for _ in 0..<128 {
            var meta = LT_MSEvent(), length: UInt32 = 0
            guard LT_MSPeek(h, &meta, nil, 0, &length) == 0, length <= 60000 else { break }
            var bytes = [UInt8](repeating: 0, count: Int(length))
            let code = bytes.withUnsafeMutableBufferPointer { p in LT_MSPeek(h, &meta, p.baseAddress, length, &length) }
            guard code == 0 else { break }
            let peer = withUnsafeBytes(of: meta.peer_id) { String(decoding: $0.prefix(Int(meta.peer_id_length)), as: UTF8.self) }
            let name = withUnsafeBytes(of: meta.name) { String(decoding: $0.prefix(Int(meta.name_length)), as: UTF8.self) }
            let event = SessionEvent(generation: meta.generation, kind: meta.kind, packet: meta.packet, request: meta.request, phase: meta.phase, exitCode: meta.exit_code, text: String(decoding: bytes.prefix(Int(length)), as: UTF8.self), peerID: peer, name: name, transfer: meta.transfer, total: meta.total, completed: meta.completed, fileState: meta.file_state, direction: meta.direction, attribute: meta.file_attribute)
            LT_MSConsume(h, meta.sequence)
            DispatchQueue.main.async { [weak self] in self?.onEvent?(event) }
        }
    }
    func report(_ completion: @escaping (String) -> Void) {
        io.async { [self] in
            var state = LT_MSSnapshot()
            let code = LT_MSStatus(handle, &state)
            let text: String
            if code == 0 && state.active != 0 {
                let phases = ["启动", "准备密钥", "打开连接", "寻找设备", "交换公钥", "等待确认", "已连接", "正在断开"]
                let phase = Int(state.phase) < phases.count ? phases[Int(state.phase)] : "未连接"
                text = "当前连接（脱敏快照）\n阶段：\(phase)\n已接收：\(state.received)\n已送达：\(state.delivered)\n待发：\(state.pending)\n超时：\(state.timeouts)\n数据报：\(state.datagrams)\n忽略：\(state.ignored)\n拒绝：\(state.rejected)\n\n完整 schema 2 报告在断开后保存。"
            } else { text = (try? String(contentsOf: reportURL, encoding: .utf8)) ?? "诊断将在连接开始后生成。" }
            let files = code == 0 ? "\n文件（脱敏）：已发送 \(state.file_sent)，已保存 \(state.file_saved)，失败 \(state.file_failed)，取消/拒绝 \(state.file_cancelled)，完成字节 \(state.file_bytes)，最后文件阶段 \(state.file_state)，原因 \(state.file_error)" : ""
            DispatchQueue.main.async { completion(text + files) }
        }
    }
    func close() { io.async { [self] in timer?.cancel(); timer = nil; if let h = handle { LT_MSFree(h); handle = nil } } }
}

#endif
