#if LANTRANS_ORIGINAL_CORE
import Foundation
import Darwin

// Same UI protocol, one serial owner of the original core; no MacSession network loop.
final class SessionTransport: SessionClient {
    var supportsTextSend: Bool { true }
    var onEvent: ((SessionEvent) -> Void)?
    let reportURL = FileManager.default.temporaryDirectory.appendingPathComponent("LanTrans-core-report.txt")
    private let io = DispatchQueue(label: "LanTrans.original-core.ui")
    private var handle: OpaquePointer?
    private var timer: DispatchSourceTimer?
    private var generation: UInt64 = 0
    private var target: [UInt8] = []
    private var proposal: LT_ICPeerOffer?
    private var peer = ""
    private var ready = false
    private var previousContacts: [PresenceContact] = []
    private var incoming: UInt32 = 0
    private var lastDiagnostic = ""
    private func emit(_ event: SessionEvent) {
        DispatchQueue.main.async { [weak self] in self?.onEvent?(event) }
    }
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) {
        io.async { [self] in
            var address = in_addr()
            guard handle == nil, inet_pton(AF_INET, ip, &address) == 1 else {
                DispatchQueue.main.async { completion(0, 1) }; return
            }
            target = withUnsafeBytes(of: address.s_addr) { Array($0) }
            guard target[0] > 0, target[0] < 224 else { DispatchQueue.main.async { completion(0, 1) }; return }
            guard generation < UInt64.max else { DispatchQueue.main.async { completion(0, 2) }; return }
            generation += 1
            var result = LT_ICCreate(&handle)
#if LANTRANS_ORIGINAL_CORE_TEST
            let args = ProcessInfo.processInfo.arguments
            func arg(_ key: String) -> String? { guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }; return args[i + 1] }
            if result == 0, let store = arg("--test-store"), let bind = UInt16(arg("--test-bind") ?? ""), let target = UInt16(arg("--test-target") ?? "") {
                let bytes = Array(store.utf8)
                result = bytes.withUnsafeBufferPointer { LT_ICTestPrepare(handle, $0.baseAddress, UInt32($0.count)) }
                if result == 0 { result = LT_ICTestAnnouncementTarget(handle, target) }
                if result == 0 { result = LT_ICTestEnableStart(handle, bind, 0) }
            } else { result = 1 }
#else
            if result == 0 { result = LT_ICPrepare(handle) }
#endif
            let name = Array("LanTrans Mac".utf8)
            if result == 0 { result = name.withUnsafeBufferPointer { LT_ICSetProfile(handle, $0.baseAddress, UInt32($0.count)) } }
            if result == 0 { result = LT_ICStart(handle) }
            let gen = generation, code = result
            DispatchQueue.main.async { completion(gen, code) }
            guard result == 0 else { if let h = handle { LT_ICFree(h) }; handle = nil; return }
            proposal = nil; peer = ""; ready = false; previousContacts = []
            emit(SessionEvent(generation: gen, kind: 1, phase: 3))
            let source = DispatchSource.makeTimerSource(queue: io)
            source.schedule(deadline: .now(), repeating: .milliseconds(100))
            source.setEventHandler { [weak self] in self?.drain() }
            timer = source; source.resume()
        }
    }
    private func drain() {
        guard let h = handle else { return }
        var contacts: [PresenceContact] = []
        for index in 0..<512 {
            var row = LT_ICPresence()
            guard LT_ICPresenceAt(h, UInt32(index), &row) == 0 else { break }
            let id = withUnsafeBytes(of: row.peer) { String(decoding: $0, as: UTF8.self) }
            let name = withUnsafeBytes(of: row.name) { String(decoding: $0.prefix(Int(row.name_length)), as: UTF8.self) }
            let address = withUnsafeBytes(of: row.ipv4) { $0.map { String($0) }.joined(separator: ".") }
            contacts.append(PresenceContact(id: id, name: name, online: row.flags & 1 != 0, away: row.flags & 2 != 0, address: address))
        }
        if contacts != previousContacts { previousContacts = contacts; emit(SessionEvent(contacts: contacts, generation: generation, kind: 12)) }
        // Every poll is bounded; only the explicitly selected IPv4 can become this UI's peer.
        for index in 0..<32 {
            var row = LT_ICPeerOffer()
            guard LT_ICPeerAt(h, UInt32(index), &row) == 0 else { break }
            let ip = withUnsafeBytes(of: row.ipv4) { Array($0) }
            if ip == target, proposal?.ticket != row.ticket, !ready {
                proposal = row
                peer = withUnsafeBytes(of: row.peer) { String(decoding: $0, as: UTF8.self) }
                let fp = withUnsafeBytes(of: row.fingerprint) { String(decoding: $0, as: UTF8.self) }
                emit(SessionEvent(generation: generation, kind: 2, peerID: peer, name: contacts.first(where: { $0.id == peer })?.name ?? "所选局域网设备"))
                emit(SessionEvent(generation: generation, kind: 3, text: fp))
                break
            }
        }
        for _ in 0..<128 {
            var meta = LT_ICEvent2(), n: UInt32 = 0
            var bytes = [UInt8](repeating: 0, count: 65536)
            let result = bytes.withUnsafeMutableBufferPointer { LT_ICRead2(h, &meta, $0.baseAddress, UInt32($0.count), &n) }
            if result == 4 { break }
            guard result == 0 else { finish(reason: "core_event_failed", failed: true); return }
            let code = String(decoding: bytes.prefix(Int(meta.code_length)), as: UTF8.self)
            let end = Int(meta.code_length + meta.text_length)
            let text = String(decoding: bytes[Int(meta.code_length)..<end], as: UTF8.self)
            let sourcePeer = String(decoding: bytes[end..<Int(n)], as: UTF8.self)
            guard LT_ICPop2(h, meta.generation, meta.sequence) == 0 else { finish(reason: "core_event_failed", failed: true); return }
            if code == "chat_authenticated", ready, sourcePeer == peer {
                incoming &+= 1
                emit(SessionEvent(generation: generation, kind: 6, packet: incoming, text: text, peerID: peer))
            } else if ready, sourcePeer == peer, let packet = UInt32(text), code == "chat_delivered" || code == "chat_timeout" {
                emit(SessionEvent(generation: generation, kind: code == "chat_delivered" ? 7 : 8, packet: packet, peerID: peer))
            } else { lastDiagnostic = code }
        }
        var state = LT_ICState()
        if LT_ICGetState(h, &state) != 0 || state.state != 3 { finish(reason: "core_stopped", failed: true) }
    }
    func trust(_ gen: UInt64, accept: Bool) {
        io.async { [self] in
            guard gen == generation, let h = handle, let row = proposal, !ready else { return }
            guard accept else { finish(reason: "trust_declined"); return }
            let result = withUnsafeBytes(of: row.peer) { p in withUnsafeBytes(of: row.fingerprint) { f in
                LT_ICConfirmPeer(h, p.bindMemory(to: UInt8.self).baseAddress, 68, row.ticket, f.bindMemory(to: UInt8.self).baseAddress, 64)
            } }
            if result == 0 { ready = true; emit(SessionEvent(generation: gen, kind: 4)) }
            else { finish(reason: "trust_offer_expired", failed: true) }
        }
    }
    func send(_ text: String, generation gen: UInt64, completion: @escaping (UInt64, Int32) -> Void) {
        io.async { [self] in
            var packet: UInt32 = 0
            let bytes = Array(text.utf8), identity = Array(peer.utf8)
            let result: Int32
            if gen != generation || !ready || handle == nil { result = 5 }
            else { result = identity.withUnsafeBufferPointer { p in bytes.withUnsafeBufferPointer { t in
                LT_ICSendTextTracked(handle, p.baseAddress, UInt32(p.count), t.baseAddress, UInt32(t.count), &packet)
            } } }
            let request = UInt64(packet)
            DispatchQueue.main.async { completion(request, result) }
            if result == 0 { emit(SessionEvent(generation: gen, kind: 5, packet: packet, request: request, text: text, peerID: peer)) }
        }
    }
    func disconnect(_ gen: UInt64) { io.async { [self] in if gen == generation { finish(reason: "disconnected") } } }
    private func finish(reason: String, failed: Bool = false) {
        timer?.cancel(); timer = nil
        if let h = handle { LT_ICFree(h); handle = nil }
        ready = false; proposal = nil
        emit(SessionEvent(generation: generation, kind: 10, exitCode: failed ? 1 : 0, text: reason))
    }
    func report(_ completion: @escaping (String) -> Void) {
        io.async { [self] in
            var state = LT_ICState(), stats = LT_ICReceiveStats()
            let code = LT_ICGetState(handle, &state)
            _ = LT_ICGetReceiveStats(handle, &stats)
            let text = "原 IPMessenger 内核接入候选\n状态：\(code == 0 ? String(state.state) : "未启动")\n准入：\(stats.admitted)，丢弃：\(stats.dropped)\n最近诊断：\(lastDiagnostic)\n文件接线仍待完成。"
            DispatchQueue.main.async { completion(text) }
        }
    }
    func close() { io.async { [self] in finish(reason: "closed") } }
}
#endif
