#if LANTRANS_ORIGINAL_CORE
import Foundation
import Darwin

// Decode the local metadata contract without JSON floating-point conversion of IDs.
struct OriginalFileMetadata: Decodable {
    let context: String?
    let generation: String, transfer: String, total: String, completed: String
    let state: UInt32, direction: UInt32, attribute: UInt32
    let error: Int32
    let name: String
    private static func decimal(_ value: String) -> UInt64? {
        guard !value.isEmpty, value.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) else { return nil }
        return UInt64(value)
    }
    static func event(_ text: String, generation: UInt64, nativeGeneration: UInt64, peer: String, expectedContext: UInt64? = nil) -> SessionEvent? {
        guard generation != 0, nativeGeneration != 0, peer.utf8.count == 68,
              let data = text.data(using: .utf8), data.count <= 32768,
              let value = try? JSONDecoder().decode(Self.self, from: data),
              decimal(value.generation) == nativeGeneration,
              let id = decimal(value.transfer), id != 0,
              let total = decimal(value.total), let done = decimal(value.completed), done <= total,
              (1...8).contains(value.state), (0...1).contains(value.direction),
              value.name.utf8.count <= 4096, !value.name.utf8.contains(0) else { return nil }
        if let expectedContext {
            guard expectedContext != 0, let context = value.context, decimal(context) == expectedContext else { return nil }
        }
        let bound = FileBinding(generation: generation, nativeGeneration: nativeGeneration, peer: peer, transfer: id, context: expectedContext ?? 0)
        return SessionEvent(fileBinding: bound, generation: generation, kind: 11, exitCode: value.error,
                            text: value.name, peerID: peer, transfer: id, total: total, completed: done,
                            fileState: value.state, direction: value.direction, attribute: value.attribute)
    }
}

// Same UI protocol, one serial owner of the original core; no MacSession network loop.
final class SessionTransport: SessionClient {
    var supportsTextSend: Bool { true }
    var supportsImageSend: Bool { true }
    var supportsDirectorySend: Bool { true }
    var requiresBoundFileSource: Bool { true }
#if LANTRANS_ORIGINAL_CORE_TEST
    private var filesGeneration: UInt64 = 0
#endif
    private var fileContext: LT_ICFileContext?
    private var publishedSource: FileSourceBinding?
    var onEvent: ((SessionEvent) -> Void)?
    let reportURL = FileManager.default.temporaryDirectory.appendingPathComponent("LanTrans-core-report.txt")
    private let io = DispatchQueue(label: "LanTrans.original-core.ui")
    private var handle: OpaquePointer?
#if LANTRANS_ORIGINAL_CORE_TEST
    private var testHoldDrain = false
    private var testPrepareError: Int32 = 0
    private var testHoldCompletions = false
    private var testCompletions: [() -> Void] = []
#endif
    private var timer: DispatchSourceTimer?
    private var generation: UInt64 = 0
    private var target: [UInt8] = []
    private var proposal: LT_ICPeerOffer?
    private var peer = ""
    private var fileEvents: [UInt64: SessionEvent] = [:]
    private var fileOrder: [UInt64] = []
    private var ready = false
    private var previousContacts: [PresenceContact] = []
    private var incoming: UInt32 = 0
    private var lastDiagnostic = ""
    // Fixed local categories only; no endpoints, paths, file bodies or key data.
    private var fileContextReasons: [String: UInt32] = [:]
    private let contextReasonNames: Set<String> = ["file_context_crypto_rejected", "file_context_crypto_changed", "file_context_endpoint_changed", "file_context_peer_exit", "file_context_presence_expired", "file_context_presence_restored", "file_context_options_changed", "file_context_profile_changed", "file_request_accepted", "file_request_complete", "file_request_authorized", "file_request_rejected", "file_body_started", "file_transfer_failed", "file_transfer_sent", "file_transfer_saved", "file_request_outer_rejected", "file_request_encoding_rejected", "file_request_rsa_rejected", "file_request_cbc_rejected", "file_request_signature_rejected", "file_request_fields_rejected", "file_request_grant_rejected"]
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
#if LANTRANS_ORIGINAL_CORE_TEST
            testHoldDrain = false
#endif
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
    private func binding(_ row: LT_ICPeerOffer) -> TrustBinding {
        TrustBinding(peer: withUnsafeBytes(of: row.peer) { String(decoding:$0,as:UTF8.self) }, ticket: row.ticket,
                     fingerprint: withUnsafeBytes(of:row.fingerprint) { String(decoding:$0,as:UTF8.self) },
                     address: withUnsafeBytes(of:row.ipv4) { Array($0) }, port: row.port)
    }
    // io owns snapshots; native commands revalidate atomically in the directory.
    private func refreshFiles() {
        guard ready, let h = handle else { return }
        var state = LT_ICState(), snapshot = LT_ICFileContext()
        let identity = Array(peer.utf8)
        guard LT_ICGetState(h, &state) == 0 else { return }
        let result = identity.withUnsafeBufferPointer {
            LT_ICFilesPrepare(h, state.generation, $0.baseAddress, UInt32($0.count), &snapshot)
        }
#if LANTRANS_ORIGINAL_CORE_TEST
        testPrepareError = result == 0 ? snapshot.error : result
#endif
        let source: FileSourceBinding?
        if result == 0, snapshot.state == 1, snapshot.context != 0 {
            fileContext = snapshot
#if LANTRANS_ORIGINAL_CORE_TEST
            filesGeneration = 0
#endif
            source = FileSourceBinding(generation: generation, nativeGeneration: snapshot.generation, peer: peer, context: snapshot.context)
        } else { fileContext = nil; source = nil }
        if source != publishedSource {
            publishedSource = source; fileEvents.removeAll(); fileOrder.removeAll()
            emit(SessionEvent(fileSourceBinding: source, generation: generation, kind: 13))
        }
    }
    private func drain() {
#if LANTRANS_ORIGINAL_CORE_TEST
        if testHoldDrain { return }
#endif
        guard let h = handle else { return }
        refreshFiles()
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
                emit(SessionEvent(trustBinding: binding(row), generation: generation, kind: 3, text: fp))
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
            if code == "file_event", ready, sourcePeer == peer {
                // Refresh before decoding: a revoked old event must never revive
                // a card after new Ready, even if already queued in the Facade.
                refreshFiles()

                if let context = fileContext {
                    guard let data = text.data(using: .utf8),
                          let metadata = try? JSONDecoder().decode(OriginalFileMetadata.self, from: data),
                          metadata.context == String(context.context) else { continue }
                } else {
#if LANTRANS_ORIGINAL_CORE_TEST
                    if filesGeneration == 0 { continue }
#else
                    continue
#endif
                }
                var state = LT_ICState()
                guard LT_ICGetState(h, &state) == 0, state.state == 3,
                      let event = OriginalFileMetadata.event(text, generation: generation, nativeGeneration: state.generation, peer: sourcePeer, expectedContext: fileContext?.context) else {
                    finish(reason: "core_file_metadata_failed", failed: true); return
                }
                if fileEvents[event.transfer] == nil { fileOrder.append(event.transfer) }
                fileEvents[event.transfer] = event
                if fileOrder.count > 100 { fileEvents.removeValue(forKey: fileOrder.removeFirst()) }
                emit(event)
            } else if code == "chat_authenticated", ready, sourcePeer == peer {
                incoming &+= 1
                emit(SessionEvent(generation: generation, kind: 6, packet: incoming, text: text, peerID: peer))
            } else if ready, sourcePeer == peer, let packet = UInt32(text), code == "chat_delivered" || code == "chat_timeout" {
                emit(SessionEvent(generation: generation, kind: code == "chat_delivered" ? 7 : 8, packet: packet, peerID: peer))
            } else {
                lastDiagnostic = code
                if contextReasonNames.contains(code) { let previous = fileContextReasons[code, default: 0]; fileContextReasons[code] = previous > UInt32.max - (UInt32(text) ?? 1) ? UInt32.max : previous + (UInt32(text) ?? 1) }
            }
        }
        var state = LT_ICState()
        if LT_ICGetState(h, &state) != 0 || state.state != 3 { finish(reason: "core_stopped", failed: true) }
    }
    // Legacy generation-only actions cannot authorize this transport.
    func trust(_ gen: UInt64, accept: Bool) {}
    func trust(_ offer: TrustOffer, accept: Bool) {
        io.async { [self] in
            guard offer.generation == generation, let h = handle, let row = proposal, !ready,
                  let shown = offer.binding, shown == binding(row), shown.fingerprint == offer.fingerprint else { return }
            guard accept else { finish(reason: "trust_declined"); return }
            // Only the immutable snapshot carried by the displayed offer crosses native confirmation.
            let identity = Array(shown.peer.utf8), fingerprint = Array(shown.fingerprint.utf8)
            let result = identity.withUnsafeBufferPointer { p in fingerprint.withUnsafeBufferPointer { f in
                LT_ICConfirmPeer(h, p.baseAddress, UInt32(p.count), shown.ticket, f.baseAddress, UInt32(f.count))
            } }
            if result == 0 { ready = true; emit(SessionEvent(generation: offer.generation, kind: 4)) }
            else { finish(reason: "trust_offer_expired", failed: true) }
        }
    }
#if LANTRANS_ORIGINAL_CORE_TEST
    func testPauseDrain(_ pause: Bool) { io.sync { testHoldDrain = pause } }
    func testPauseCompletions(_ pause: Bool) { io.sync {
        testHoldCompletions = pause
        if !pause { let pending = testCompletions; testCompletions.removeAll(); for callback in pending { DispatchQueue.main.async(execute: callback) } }
    } }
    func testPendingCompletions() -> Int { io.sync { testCompletions.count } }
    // Inspect real Facade head without popping, while adapter drain is paused.
    func testQueuedFileContext(_ name: String) -> UInt64 { io.sync {
        guard let h = handle else { return 0 }
        for _ in 0..<128 {
            var meta = LT_ICEvent2(), n: UInt32 = 0; var bytes = [UInt8](repeating:0,count:65536)
            let status = bytes.withUnsafeMutableBufferPointer { LT_ICRead2(h,&meta,$0.baseAddress,UInt32($0.count),&n) }
            guard status == 0 else { return 0 }
            let code = String(decoding:bytes.prefix(Int(meta.code_length)),as:UTF8.self)
            if code == "file_event" {
                let text = Data(bytes[Int(meta.code_length)..<Int(meta.code_length+meta.text_length)])
                return (try? JSONDecoder().decode(OriginalFileMetadata.self,from:text)).flatMap { $0.name == name ? UInt64($0.context ?? "") : nil } ?? 0
            }
            guard LT_ICPop2(h,meta.generation,meta.sequence)==0 else { return 0 }
        }; return 0
    } }
    func testFilePrepareError() -> Int32 { io.sync { refreshFiles(); return testPrepareError } }
    func testCheckedContext() -> UInt64 { io.sync { refreshFiles(); return fileContext?.context ?? 0 } }
    func testEnableFiles() -> Bool {
        io.sync {
            guard ready, let h = handle else { return false }
            var state = LT_ICState()
            guard LT_ICGetState(h, &state) == 0 else { return false }
            let identity = Array(peer.utf8)
            let result = identity.withUnsafeBufferPointer { LT_ICFilesEnable(h, state.generation, $0.baseAddress, UInt32($0.count)) }
            if result == 0 { filesGeneration = state.generation }
            return result == 0
        }
    }
    // Test archive/loopback only: produce a real offer to exercise bound Cancel.
    func testOfferFile(_ path: String) -> UInt64 {
        io.sync {
            guard ready, let h = handle else { return 0 }
            var state = LT_ICState(), transfer: UInt64 = 0
            guard LT_ICGetState(h, &state) == 0 else { return 0 }
            let identity = Array(peer.utf8), bytes = Array(path.utf8)
            return identity.withUnsafeBufferPointer { p in
                guard LT_ICFilesEnable(h, state.generation, p.baseAddress, UInt32(p.count)) == 0 else { return 0 }
                filesGeneration = state.generation
                let result = bytes.withUnsafeBufferPointer { b in LT_ICFileCommand(h, state.generation, p.baseAddress, UInt32(p.count), 1, 0, b.baseAddress, UInt32(b.count), &transfer) }
                return result == 0 ? transfer : 0
            }
        }
    }
    // Deterministic cross-queue replacement: caller holds main delivery while io
    // installs a real native same-peer/new-endpoint proposal and queues its UI event.
    func testReplaceEndpoint(_ der: Data, otherPeer: Bool = false) -> UInt64 {
        io.sync {
            guard let h=handle, let old=proposal else { return 0 }
            let shown=binding(old);let identity=Array((otherPeer ? "LT3-"+String(repeating:"c",count:64) : shown.peer).utf8);var next=LT_ICPeerOffer()
            let port: UInt16=shown.port == 65535 ? 65534 : shown.port+1
            let result=identity.withUnsafeBufferPointer { p in shown.address.withUnsafeBufferPointer { a in der.withUnsafeBytes { k in
                LT_ICOfferPeer(h,p.baseAddress,68,k.bindMemory(to:UInt8.self).baseAddress,UInt32(k.count),a.baseAddress,4,port,&next)
            } } }
            guard result==0 else {return 0};testHoldDrain=true;proposal=next
            emit(SessionEvent(trustBinding:binding(next),generation:generation,kind:3,text:binding(next).fingerprint))
            return next.ticket
        }
    }
    func testCurrentUnconfirmed() -> Bool {
        io.sync { guard let h=handle, let current=proposal else {return false};var row=LT_ICPeerOffer()
            for i in 0..<32 {if LT_ICPeerAt(h,UInt32(i),&row) != 0 {break};if row.ticket==current.ticket {return row.known==0 && row.configured==0}}
            return false
        }
    }
#endif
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
    private func deliverFileCompletion(_ callback: @escaping () -> Void) {
#if LANTRANS_ORIGINAL_CORE_TEST
        if testHoldCompletions { testCompletions.append(callback); return }
#endif
        DispatchQueue.main.async(execute: callback)
    }
    private func currentSource(_ source: FileSourceBinding) -> Bool {
        if source.context != 0 { return source == publishedSource }
#if LANTRANS_ORIGINAL_CORE_TEST
        return filesGeneration != 0 && source.nativeGeneration == filesGeneration
#else
        return false
#endif
    }
    func offerFile(_ path: String, binding source: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void) {
        offerSource(path, binding: source, operation: 1, completion: completion)
    }
    func offerImage(_ path: String, binding source: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void) {
        offerSource(path, binding: source, operation: 5, completion: completion)
    }
    private func offerSource(_ path: String, binding source: FileSourceBinding, operation: UInt32, completion: @escaping (UInt64, Int32) -> Void) {
        io.async { [self] in
            refreshFiles()
            var state = LT_ICState(), transfer: UInt64 = 0
            var result: Int32 = 5
            if ready, source.generation == generation, source.peer == peer,
               currentSource(source), let h = handle,
               LT_ICGetState(h, &state) == 0, state.state == 3, state.generation == source.nativeGeneration {
                let identity = Array(source.peer.utf8), bytes = Array(path.utf8)
                if bytes.count <= 4096 {
                    result = identity.withUnsafeBufferPointer { p in bytes.withUnsafeBufferPointer { b in
                        if var context = fileContext, source.context == context.context {
                            return LT_ICFileCommandInContext(h, &context, p.baseAddress, UInt32(p.count), operation, 0, bytes.isEmpty ? nil : b.baseAddress, UInt32(b.count), &transfer)
                        }
#if LANTRANS_ORIGINAL_CORE_TEST
                        if source.context == 0 { return LT_ICFileCommand(h, source.nativeGeneration, p.baseAddress, UInt32(p.count), operation, 0, bytes.isEmpty ? nil : b.baseAddress, UInt32(b.count), &transfer) }
#endif
                        return 5
                    } }
                } else { result = 1 }
            }
            let id = transfer, code = result
            deliverFileCompletion { completion(id, code) }
        }
    }
    func file(_ operation: UInt32, binding shown: FileBinding, path: String?, completion: @escaping (UInt64, Int32) -> Void) {
        io.async { [self] in
            refreshFiles()
            var result: Int32 = 5, transfer: UInt64 = 0
            var state = LT_ICState()
            if ready, shown.generation == generation, shown.peer == peer, let h = handle,
               LT_ICGetState(h, &state) == 0, state.state == 3, state.generation == shown.nativeGeneration,
               let current = fileEvents[shown.transfer], current.fileBinding == shown,
               (1...3).contains(current.fileState),
               operation == 3 || ((operation == 2 || operation == 4) && current.fileState == 2 && current.direction == 0) {
                let identity = Array(shown.peer.utf8), bytes = Array((path ?? "").utf8)
                if bytes.count <= 4096 {
                    result = identity.withUnsafeBufferPointer { p in bytes.withUnsafeBufferPointer { b in
                        if var context = fileContext, shown.context == context.context {
                            return LT_ICFileCommandInContext(h, &context, p.baseAddress, UInt32(p.count), operation, shown.transfer, bytes.isEmpty ? nil : b.baseAddress, UInt32(b.count), &transfer)
                        }
#if LANTRANS_ORIGINAL_CORE_TEST
                        if shown.context == 0 { return LT_ICFileCommand(h, shown.nativeGeneration, p.baseAddress, UInt32(p.count), operation, shown.transfer, bytes.isEmpty ? nil : b.baseAddress, UInt32(b.count), &transfer) }
#endif
                        return 5
                    } }
                } else { result = 1 }
            }
            let code = result, id = transfer
            deliverFileCompletion { completion(id, code) }
        }
    }
    func disconnect(_ gen: UInt64) { io.async { [self] in if gen == generation { finish(reason: "disconnected") } } }
    private func finish(reason: String, failed: Bool = false) {
        timer?.cancel(); timer = nil
        if let h = handle { LT_ICFree(h); handle = nil }
        fileContext = nil; publishedSource = nil
#if LANTRANS_ORIGINAL_CORE_TEST
        filesGeneration = 0
#endif
        fileEvents.removeAll(); fileOrder.removeAll()
        ready = false; proposal = nil
        emit(SessionEvent(generation: generation, kind: 10, exitCode: failed ? 1 : 0, text: reason))
    }
    func report(_ completion: @escaping (String) -> Void) {
        io.async { [self] in
            var state = LT_ICState(), stats = LT_ICReceiveStats()
            let code = LT_ICGetState(handle, &state)
            _ = LT_ICGetReceiveStats(handle, &stats)
            let reasons = fileContextReasons.keys.sorted().map { "\($0)=\(fileContextReasons[$0]!)" }.joined(separator: "\n")
            let text = "原 IPMessenger 内核接入候选\n状态：\(code == 0 ? String(state.state) : "未启动")\n准入：\(stats.admitted)，丢弃：\(stats.dropped)\n最近诊断：\(lastDiagnostic)\n文件连接与请求分类：\n\(reasons.isEmpty ? "暂无记录" : reasons)"
            DispatchQueue.main.async { completion(text) }
        }
    }
    func close() { io.async { [self] in finish(reason: "closed") } }
}
#endif
