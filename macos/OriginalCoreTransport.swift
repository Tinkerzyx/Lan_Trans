#if LANTRANS_ORIGINAL_CORE
import Foundation
import Darwin
import CryptoKit

// Numeric-only bounded journal. All calls run on SessionTransport.io.
// Disk failures affect diagnostics only, never transport authorization.
final class FileTransferJournal {
    private(set) var lines: [String] = []
    private(set) var status = "memory_only"
    private let directory: URL?
    private let session = UUID().uuidString
    private var sequence: UInt64 = 0
    private var evicted: UInt64 = 0
    private let limit = 262144
    private lazy var runtimeHash: String = { guard let path=Bundle.main.executableURL, let data=try? Data(contentsOf:path) else { return "unavailable" }; return SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined() }()
    init(directory: URL?) { self.directory = directory }
    func record(_ stage: String, _ fields: [String: UInt64] = [:]) {
        let allowed: Set<String> = ["session_start", "prepare", "command", "context_revoked", "disconnect", "native", "file_event"]
        let keys: Set<String> = ["pid", "generation", "context", "transfer", "offer", "packet", "command", "suite", "category", "direction", "elapsed_ms", "done", "total", "dropped", "facade_dropped", "error", "options", "crypto", "flags", "revision", "result", "state", "operation", "format","idle_ms","tick_gap_ms","pending_bytes","output_offset","output_payload","producer_status","producer_ms","socket_writable","io_flags","drain_updates","send_idle_max_ms","select_calls","select_zero","select_writable","select_unwritable","select_errors","send_calls","send_positive","send_short","send_again","send_intr","send_errors","stall_tick_max_ms","stall_tick_current_ms","pending_max","tcp_info_known","tcp_send_window","tcp_send_buffer","tcp_retransmit_bytes","tcp_rto_ms"]
        guard allowed.contains(stage), fields.keys.allSatisfy({ keys.contains($0) }) else { return }
        if sequence < UInt64.max { sequence += 1 }
        var value = fields.mapValues(String.init)
        value["runtime_sha256"] = runtimeHash; value["schema"] = "1"; value["side"] = "mac"; value["stage"] = stage
        value["session"] = session; value["sequence"] = String(sequence)
        value["time_ms"] = String(UInt64(max(0, Date().timeIntervalSince1970 * 1000)))
        if lines.count == 128 { lines.removeFirst(); if evicted < UInt64.max { evicted += 1 } }
        value["memory_evicted"] = String(evicted)
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
              let line = String(data: data, encoding: .utf8) else { return }
        lines.append(line)
        guard let directory else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            var st = stat()
            guard lstat(directory.path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR, st.st_uid == getuid() else { status = "directory_unavailable"; return }
            let path = directory.appendingPathComponent("file-transfer.jsonl").path
            let fd = open(path, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC, 0o600)
            guard fd >= 0 else { status = "open_failed"; return }
            defer { Darwin.close(fd) }
            guard fstat(fd, &st) == 0, st.st_mode & S_IFMT == S_IFREG, st.st_uid == getuid(), fchmod(fd, 0o600) == 0 else { status = "file_unavailable"; return }
            // Rotate before append, keeping only two bounded files.
            if st.st_size >= limit {
                let previous = directory.appendingPathComponent("file-transfer.previous.jsonl").path
                guard rename(path, previous) == 0 else { status = "rotation_failed"; return }
                let fresh = open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
                guard fresh >= 0 else { status = "rotation_open_failed"; return }
                defer { Darwin.close(fresh) }
                let bytes = Array((line + "\n").utf8)
                status = bytes.withUnsafeBytes { Darwin.write(fresh, $0.baseAddress, $0.count) } == bytes.count ? "ok" : "write_failed"
            } else {
                let bytes = Array((line + "\n").utf8)
                status = bytes.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) } == bytes.count ? "ok" : "write_failed"
            }
        } catch { status = "directory_unavailable" }
    }
    private func persistedTail() -> [String] {
        guard let directory else { return [] }
        let numeric: Set<String> = ["pid","generation","context","transfer","offer","packet","command","suite","category","direction","elapsed_ms","done","total","dropped","facade_dropped","error","options","crypto","flags","revision","result","state","operation","format","idle_ms","tick_gap_ms","pending_bytes","output_offset","output_payload","producer_status","producer_ms","socket_writable","io_flags","drain_updates","send_idle_max_ms","select_calls","select_zero","select_writable","select_unwritable","select_errors","send_calls","send_positive","send_short","send_again","send_intr","send_errors","stall_tick_max_ms","stall_tick_current_ms","pending_max","tcp_info_known","tcp_send_window","tcp_send_buffer","tcp_retransmit_bytes","tcp_rto_ms","sequence","time_ms","memory_evicted"]
        let stages: Set<String> = ["session_start","prepare","command","context_revoked","disconnect","native","file_event"]
        var rows: [String] = []
        for name in ["file-transfer.previous.jsonl","file-transfer.jsonl"] {
            let fd=open(directory.appendingPathComponent(name).path,O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            if fd < 0 { continue }; defer { Darwin.close(fd) }
            var st=stat();guard fstat(fd,&st)==0,st.st_mode & S_IFMT == S_IFREG,st.st_uid==getuid(),st.st_size<=limit+4096 else { continue }
            var bytes=[UInt8](repeating:0,count:limit+4096);let count=bytes.withUnsafeMutableBytes { Darwin.read(fd,$0.baseAddress,$0.count) }
            if count<=0 { continue }
            for line in String(decoding:bytes.prefix(count),as:UTF8.self).split(separator:"\n") {
                guard let data=String(line).data(using:.utf8),let value=(try? JSONSerialization.jsonObject(with:data)) as? [String:String],
                      value["schema"]=="1",value["side"]=="mac",stages.contains(value["stage"] ?? ""),UUID(uuidString:value["session"] ?? "") != nil else { continue }
                let hash=value["runtime_sha256"] ?? "";guard hash=="unavailable" || (hash.utf8.count==64 && hash.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })) else { continue }
                guard value.allSatisfy({ key,v in ["schema","side","stage","session","runtime_sha256"].contains(key) || (numeric.contains(key) && UInt64(v) != nil) }) else { continue }
                rows.append(String(line));if rows.count>128 {rows.removeFirst()}
            }
        }
        return rows
    }
    var report: String {
        var records=persistedTail()
        for line in lines { if !records.contains(line) { records.append(line) } }
        records=Array(records.suffix(128))
        return "日志：\(status)，导出最近\(records.count)条，当前内存淘汰\(evicted)条\n" + records.joined(separator:"\n")
    }
}
private struct NativeFileTrace: Decodable {
    let generation, context, transfer, offer, packet, command, suite, category, direction, elapsed_ms, done, total, dropped: UInt64
    let error: Int32
    let facade_dropped: UInt64?
    let idle_ms, tick_gap_ms, pending_bytes, output_offset, output_payload, producer_status, producer_ms, socket_writable, io_flags: UInt64?
    let drain_updates, send_idle_max_ms, select_calls, select_zero, select_writable, select_unwritable, select_errors, send_calls, send_positive, send_short, send_again, send_intr, send_errors, stall_tick_max_ms, stall_tick_current_ms, pending_max, tcp_info_known, tcp_send_window, tcp_send_buffer, tcp_retransmit_bytes, tcp_rto_ms: UInt64?
    let format: UInt64
    var fields: [String: UInt64] {
        var value: [String: UInt64] = ["generation":generation,"context":context,"transfer":transfer,"offer":offer,"packet":packet,"command":command,"suite":suite,"category":category,"direction":direction,"elapsed_ms":elapsed_ms,"done":done,"total":total,"dropped":dropped,"error":UInt64(UInt32(bitPattern:error)),"facade_dropped":facade_dropped ?? 0,"format":format]
        if category == 203 {
            let stall: [String:UInt64?] = ["idle_ms":idle_ms,"tick_gap_ms":tick_gap_ms,"pending_bytes":pending_bytes,"output_offset":output_offset,"output_payload":output_payload,"producer_status":producer_status,"producer_ms":producer_ms,"socket_writable":socket_writable,"io_flags":io_flags]
            for (key, field) in stall { if let field { value[key] = field } }
        }
        let sender: [String:UInt64?] = ["drain_updates":drain_updates,"send_idle_max_ms":send_idle_max_ms,"select_calls":select_calls,"select_zero":select_zero,"select_writable":select_writable,"select_unwritable":select_unwritable,"select_errors":select_errors,"send_calls":send_calls,"send_positive":send_positive,"send_short":send_short,"send_again":send_again,"send_intr":send_intr,"send_errors":send_errors,"stall_tick_max_ms":stall_tick_max_ms,"stall_tick_current_ms":stall_tick_current_ms,"pending_max":pending_max,"tcp_info_known":tcp_info_known,"tcp_send_window":tcp_send_window,"tcp_send_buffer":tcp_send_buffer,"tcp_retransmit_bytes":tcp_retransmit_bytes,"tcp_rto_ms":tcp_rto_ms]
        for (key, field) in sender { if let field { value[key] = field } }
        return value
    }
}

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
              let total = decimal(value.total), let done = decimal(value.completed), (done <= total || ((value.attribute & 255) == 2 && (total == 0 || (value.state == 7 && (value.error == 19 || value.error == 6))))),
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
    var onInboxEvent: ((SessionEvent) -> Void)?
#if LANTRANS_ORIGINAL_CORE_TEST
    private var inboxEnabled=false
    func testBackgroundReceive() {io.sync {inboxEnabled=true}}
    var supportsBackgroundReceive:Bool {inboxEnabled}
#else
    var supportsBackgroundReceive:Bool {true}
#endif
    private var inboxTrustOffers:[UInt64:LT_ICPeerOffer]=[:]
    private var declinedInboxTickets=Set<UInt64>()
    private var inboxStates:[String:UInt32]=[:]
    private func emitInbox(_ event:SessionEvent) {DispatchQueue.main.async { [weak self] in self?.onInboxEvent?(event)}}
    func inboxFile(_ operation:UInt32,binding:FileBinding,path:String?,completion:@escaping(Int32)->Void) {
        io.async { [self] in
            guard let h=handle,binding.generation==generation else {DispatchQueue.main.async {completion(5)};return}
            var context=LT_ICFileContext();let identity=Array(binding.peer.utf8),bytes=Array((path ?? "").utf8)
            var result=identity.withUnsafeBufferPointer {LT_ICInboxContext(h,binding.nativeGeneration,$0.baseAddress,UInt32($0.count),&context)}
            if result==0 && context.context==binding.context {result=identity.withUnsafeBufferPointer {p in bytes.withUnsafeBufferPointer {v in LT_ICInboxCommand(h,&context,p.baseAddress,UInt32(p.count),operation,binding.transfer,v.baseAddress,UInt32(v.count))}}}else{result=5}
            DispatchQueue.main.async {completion(result)}
        }
    }
    private func backgroundTrust(_ offer:TrustOffer,accept:Bool) {
        guard offer.generation==generation,let h=handle,let shown=offer.binding,let row=inboxTrustOffers[shown.ticket],shown==inboxBinding(row) else{return}
        inboxTrustOffers.removeValue(forKey:shown.ticket)
        guard accept else{declinedInboxTickets.insert(shown.ticket);return}
        let p=Array(shown.peer.utf8),f=Array(shown.fingerprint.utf8)
        let code=p.withUnsafeBufferPointer {p in f.withUnsafeBufferPointer {f in LT_ICConfirmPeer(h,p.baseAddress,UInt32(p.count),shown.ticket,f.baseAddress,UInt32(f.count))}}
        if code != 0 {emitInbox(SessionEvent(generation:generation,kind:23,exitCode:code,text:"设备信任未建立，请重试。"))}
    }
    private func inboxBinding(_ row:LT_ICPeerOffer)->TrustBinding {var value=binding(row);value.background=true;return value}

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
    private var testManualTrust = true
    func testAutomaticTrust(_ enabled: Bool) { io.sync { testManualTrust = !enabled } }
    private var testPrepareError: Int32 = 0
    private var testHoldCompletions = false
    private var testCompletions: [() -> Void] = []
#endif
    private var timer: DispatchSourceTimer?
    private var generation: UInt64 = 0
    private var target: [UInt8] = []
    private var selectedPresence: PresenceContact?
    private var visible = true
    func localIdentity(completion: @escaping (String) -> Void) {
        io.async { [self] in
            var bytes=[UInt8](repeating:0,count:256);var length:UInt32=0
            let result=handle.map { LT_ICCopyIdentity($0,&bytes,UInt32(bytes.count),&length) } ?? 5
            let value=result==0 ? String(decoding:bytes.prefix(Int(length)),as:UTF8.self) : ""
            DispatchQueue.main.async { completion(value) }
        }
    }
    func setDisplayName(_ name: String, completion: @escaping (Int32) -> Void) {
        io.async { [self] in
            let bytes=Array(name.utf8)
            let result=handle.map { h in bytes.withUnsafeBufferPointer { LT_ICSetProfile(h,$0.baseAddress,UInt32($0.count)) } } ?? 0
            DispatchQueue.main.async { completion(result) }
        }
    }
    func refreshContacts(completion: @escaping (Int32) -> Void) {
        io.async { [self] in
            let code=handle.map { LT_ICRefreshContacts($0) } ?? 5
            DispatchQueue.main.async { completion(code) }
        }
    }
    func setVisible(_ value: Bool, completion: @escaping (Int32) -> Void) {
        io.async { [self] in
            let code = handle.map { LT_ICSetVisible($0, value ? 1 : 0) } ?? 0
            if code == 0 { visible = value }
            DispatchQueue.main.async { completion(code) }
        }
    }
    var supportsDiscovery: Bool { true }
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
    private let journal: FileTransferJournal = {
#if LANTRANS_ORIGINAL_CORE_TEST
        let args = ProcessInfo.processInfo.arguments
        let root: URL? = args.firstIndex(of: "--test-store").flatMap { $0 + 1 < args.count ? URL(fileURLWithPath: args[$0 + 1]).deletingLastPathComponent().appendingPathComponent("diagnostics") : nil }
#else
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("LanTrans/Diagnostics", isDirectory: true)
#endif
        let journal = FileTransferJournal(directory: root)
        journal.record("session_start", ["pid": UInt64(ProcessInfo.processInfo.processIdentifier)])
        return journal
    }()
    private var lastPrepareLog: [UInt64] = []
    private var lastRequestFinding = "尚无请求拒绝记录"
    private var lastTransferStop = "尚无传输停止记录"
    private func explain(_ trace: NativeFileTrace) {
        let side = trace.direction == 1 ? "Mac发送流程" : "Mac接收流程"
        let parameters = "command=0x" + String(trace.command,radix:16) + " suite=0x" + String(trace.suite,radix:16) + " offer=" + String(trace.offer) + " packet=" + String(trace.packet)
        let reasons: [UInt64:String] = [8:"请求外层格式、身份或加密标志未满足要求",9:"请求算法、编码或长度不符合要求",10:"请求RSA密钥解封失败",11:"请求CBC解密或填充检查失败",12:"请求签名或末尾NUL检查失败",13:"已解密验证，请求字段不符合要求",14:"请求认证后，文件授权或生命周期不匹配"]
        if let reason = reasons[trace.category] {
            lastRequestFinding = side + "：" + reason + "；" + parameters
            if trace.category == 8 && trace.format == 1 && trace.command != 0 && trace.command & 0xc00800 != 0xc00800 {
                lastRequestFinding += "。收到的请求缺少所需加密标志"
                if trace.suite == 0x40100004 { lastRequestFinding += "；与Windows旧公钥能力缓存反例一致，须对照Windows本次缓存日志确认" }
            }
        }
        if [104,105,106,107,108,201,202].contains(trace.category) {
            lastTransferStop = side + " category=" + String(trace.category) + " error=" + String(trace.error) + "；" + parameters
        }
    }
    private var executableHash: String { guard let path = Bundle.main.executableURL, let data = try? Data(contentsOf: path) else { return "unavailable" }; return SHA256.hash(data: data).map { String(format:"%02x",$0) }.joined() }
    private let contextReasonNames: Set<String> = ["file_context_crypto_rejected", "file_context_crypto_changed", "file_context_endpoint_changed", "file_context_peer_exit", "file_context_presence_expired", "file_context_presence_restored", "file_context_options_changed", "file_context_profile_changed", "file_request_accepted", "file_request_complete", "file_request_authorized", "file_request_rejected", "file_body_started", "file_transfer_failed", "file_transfer_sent", "file_transfer_saved", "file_request_outer_rejected", "file_request_encoding_rejected", "file_request_rsa_rejected", "file_request_cbc_rejected", "file_request_signature_rejected", "file_request_fields_rejected", "file_request_grant_rejected"]
    private func emit(_ event: SessionEvent) {
        DispatchQueue.main.async { [weak self] in self?.onEvent?(event) }
    }
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) {
        start(ip, selection: nil, completion: completion)
    }
    func browse(completion: @escaping (UInt64, Int32) -> Void) {
        start(nil, selection: nil, completion: completion)
    }
    func connectContact(_ contact: PresenceContact, completion: @escaping (UInt64, Int32) -> Void) {
        guard contact.online, contact.port != 0, contact.id.hasPrefix("LT3-"), contact.id.utf8.count == 68,
              contact.id.dropFirst(4).allSatisfy({ $0.isHexDigit }) else { completion(0, 1); return }
        io.async { [self] in
            if supportsBackgroundReceive,let h=handle {
                _=LT_ICUnselectFiles(h)
                var address=in_addr();guard inet_pton(AF_INET,contact.address,&address)==1 else {DispatchQueue.main.async {completion(0,1)};return}
                target=withUnsafeBytes(of:address.s_addr) {Array($0)};selectedPresence=contact
                peer="";ready=false;proposal=nil;publishedSource=nil;fileContext=nil;fileEvents.removeAll();fileOrder.removeAll();lastPrepareLog=[]
                DispatchQueue.main.async {completion(self.generation,0)}
            }else{start(contact.address,selection:contact,completion:completion)}
        }
    }
    private func start(_ ip: String?, selection: PresenceContact?, completion: @escaping (UInt64, Int32) -> Void) {
        io.async { [self] in
            guard handle == nil else {
                DispatchQueue.main.async { completion(0, 1) }; return
            }
            target = []
            if let ip {
                var address = in_addr()
                guard inet_pton(AF_INET, ip, &address) == 1 else { DispatchQueue.main.async { completion(0, 1) }; return }
                target = withUnsafeBytes(of: address.s_addr) { Array($0) }
                guard target[0] > 0, target[0] < 224 else { DispatchQueue.main.async { completion(0, 1) }; return }
            }
            selectedPresence = selection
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
            let name = Array(MacPreferences.load().displayName.utf8)
            if result == 0 { result = name.withUnsafeBufferPointer { LT_ICSetProfile(handle, $0.baseAddress, UInt32($0.count)) } }
            if result == 0 { result = LT_ICSetVisible(handle, visible ? 1 : 0) }
            if result == 0 { result = LT_ICStart(handle) }
            if result == 0 && supportsBackgroundReceive {
                result = LT_ICInboxStart(handle)
                journal.record("prepare",["generation":generation,"state":result==0 ? 1:0,"result":UInt64(UInt32(bitPattern:result))])
            }
                        let gen = generation, code = result
            DispatchQueue.main.async { completion(gen, code) }
            guard result == 0 else { if let h = handle { LT_ICFree(h) }; handle = nil; return }
            proposal = nil; peer = ""; ready = false; previousContacts = []; lastPrepareLog = []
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
        var caps = LT_ICPeerFileCapabilities()
        _ = identity.withUnsafeBufferPointer { LT_ICGetPeerFileCapabilities(h,state.generation,$0.baseAddress,UInt32($0.count),&caps) }
        let values = [UInt64(snapshot.state), UInt64(UInt32(bitPattern:snapshot.error)), snapshot.context, UInt64(caps.options), UInt64(caps.crypto), UInt64(caps.flags), caps.revision, UInt64(UInt32(bitPattern:result))]
        if values != lastPrepareLog {
            lastPrepareLog = values
            journal.record("prepare", ["generation":state.generation,"context":snapshot.context,"state":UInt64(snapshot.state),"error":UInt64(UInt32(bitPattern:snapshot.error)),"result":UInt64(UInt32(bitPattern:result)),"options":UInt64(caps.options),"crypto":UInt64(caps.crypto),"flags":UInt64(caps.flags),"revision":caps.revision])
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
            contacts.append(PresenceContact(id: id, name: name, online: row.flags & 1 != 0, away: row.flags & 2 != 0, address: address, port: row.port))
        }
        if contacts != previousContacts { previousContacts = contacts; emit(SessionEvent(contacts: contacts, generation: generation, kind: 12)) }
        // Every poll is bounded; only the explicitly selected IPv4 can become this UI's peer.
        for index in 0..<32 {
            var row = LT_ICPeerOffer()
            guard LT_ICPeerAt(h, UInt32(index), &row) == 0 else { break }
            let ip = withUnsafeBytes(of: row.ipv4) { Array($0) }
            let identity = withUnsafeBytes(of: row.peer) { String(decoding: $0, as: UTF8.self) }
            // Browsing never selects the first response. A clicked row binds both
            // identity and endpoint; native key/cache consistency checks follow.
            let selected = selectedPresence.map { chosen in
                chosen.id == identity && chosen.port == row.port && contacts.contains {
                    $0.id == chosen.id && $0.online && $0.address == chosen.address && $0.port == chosen.port
                }
            } ?? true
            if !target.isEmpty, ip == target, selected, proposal?.ticket != row.ticket, !ready {
                proposal = row
                peer = withUnsafeBytes(of: row.peer) { String(decoding: $0, as: UTF8.self) }
                let fp = withUnsafeBytes(of: row.fingerprint) { String(decoding: $0, as: UTF8.self) }
                emit(SessionEvent(generation: generation, kind: 2, peerID: peer, name: contacts.first(where: { $0.id == peer })?.name ?? "所选局域网设备"))
#if LANTRANS_ORIGINAL_CORE_TEST
                if testManualTrust {
                    emit(SessionEvent(trustBinding: binding(row), generation: generation, kind: 3, text: fp))
                    break
                }
#endif
                // Only the explicitly selected, validated key/endpoint is
                // remembered. Native confirmation rechecks its exact ticket;
                // Store still rejects an existing identity/key conflict.
                if supportsBackgroundReceive && row.known==0 {emit(SessionEvent(trustBinding:binding(row),generation:generation,kind:3,text:fp))}
                else {trust(TrustOffer(generation: generation, fingerprint: fp, peer: peer, binding: binding(row)), accept: true)}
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
            if supportsBackgroundReceive && code=="file_event" {
                var background=LT_ICFileContext();let identity=Array(sourcePeer.utf8)
                let result=identity.withUnsafeBufferPointer {LT_ICInboxContext(h,meta.generation,$0.baseAddress,UInt32($0.count),&background)}
                if result==0,var event=OriginalFileMetadata.event(text,generation:generation,nativeGeneration:meta.generation,peer:sourcePeer,expectedContext:background.context) {
                    let key="\(sourcePeer):\(background.context):\(event.transfer)"
                    if inboxStates[key] != event.fileState {journal.record("file_event",["generation":meta.generation,"context":background.context,"transfer":event.transfer,"state":UInt64(event.fileState),"error":UInt64(UInt32(bitPattern:event.exitCode)),"direction":UInt64(event.direction),"done":event.completed,"total":event.total]);if inboxStates.count>=100 {inboxStates.removeAll()};inboxStates[key]=event.fileState}
                    event.kind=21;event.name=contacts.first(where:{$0.id==sourcePeer})?.name ?? "局域网设备";emitInbox(event);continue
                }
            }
            if supportsBackgroundReceive && code=="inbox_trust_required" {
                for i in 0..<32 {var row=LT_ICPeerOffer();if LT_ICPeerAt(h,UInt32(i),&row) != 0 {break}
                    let id=withUnsafeBytes(of:row.peer) {String(decoding:$0,as:UTF8.self)}
                    if id==text && inboxTrustOffers[row.ticket]==nil && !declinedInboxTickets.contains(row.ticket) {inboxTrustOffers[row.ticket]=row;let shown=inboxBinding(row);emitInbox(SessionEvent(trustBinding:shown,generation:generation,kind:20,text:shown.fingerprint,peerID:id,name:contacts.first(where:{$0.id==id})?.name ?? "局域网设备"))}
                }
            } else if supportsBackgroundReceive && code=="chat_authenticated",(sourcePeer != peer || !ready) {
                incoming &+= 1;emitInbox(SessionEvent(generation:generation,kind:22,packet:incoming,text:text,peerID:sourcePeer,name:contacts.first(where:{$0.id==sourcePeer})?.name ?? "局域网设备"))
            } else if code == "file_trace" {
                if let data = text.data(using:.utf8), let trace = try? JSONDecoder().decode(NativeFileTrace.self,from:data),
                   trace.direction <= 1, trace.category < 15 || (101...108).contains(trace.category) || (201...203).contains(trace.category) {
                    explain(trace)
                    journal.record("native",trace.fields)
                }
            } else if code == "file_event", ready, sourcePeer == peer {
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
                if fileEvents[event.transfer]?.fileState != event.fileState || fileEvents[event.transfer]?.exitCode != event.exitCode {
                    journal.record("file_event", ["generation":state.generation,"context":fileContext?.context ?? 0,"transfer":event.transfer,"state":UInt64(event.fileState),"category":100+UInt64(event.fileState),"error":UInt64(UInt32(bitPattern:event.exitCode)),"direction":UInt64(event.direction),"done":event.completed,"total":event.total])
                    if event.fileState >= 4 { lastTransferStop = (event.direction == 1 ? "Mac发送流程" : "Mac接收流程") + " state=" + String(event.fileState) + " error=" + String(event.exitCode) + " transfer=" + String(event.transfer) }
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
                if code.hasPrefix("file_context_"), contextReasonNames.contains(code) { let reasons=["file_context_crypto_rejected","file_context_crypto_changed","file_context_endpoint_changed","file_context_peer_exit","file_context_presence_expired","file_context_presence_restored","file_context_options_changed","file_context_profile_changed"];journal.record("context_revoked", ["generation":generation,"category":UInt64(301+(reasons.firstIndex(of:code) ?? 0))]);lastTransferStop="Mac文件连接撤销："+code }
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
            if offer.binding?.background==true {backgroundTrust(offer,accept:accept);return}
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
            journal.record("command", ["generation":generation,"operation":UInt64(operation),"transfer":transfer,"direction":1,"result":UInt64(UInt32(bitPattern:result))])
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
            journal.record("command", ["generation":generation,"operation":UInt64(operation),"transfer":shown.transfer,"direction":UInt64(fileEvents[shown.transfer]?.direction ?? 2),"result":UInt64(UInt32(bitPattern:result))])
            let code = result, id = transfer
            deliverFileCompletion { completion(id, code) }
        }
    }
    func disconnect(_ gen: UInt64) { io.async { [self] in if gen == generation { finish(reason: "disconnected") } } }
    private func finish(reason: String, failed: Bool = false) {
        journal.record("disconnect", ["generation":generation,"error":failed ? 1 : 0])
        timer?.cancel(); timer = nil
        if let h = handle { LT_ICFree(h); handle = nil }
        fileContext = nil; publishedSource = nil
#if LANTRANS_ORIGINAL_CORE_TEST
        filesGeneration = 0
#endif
        fileEvents.removeAll(); fileOrder.removeAll()
        ready = false; proposal = nil; selectedPresence = nil; target = []
        emit(SessionEvent(generation: generation, kind: 10, exitCode: failed ? 1 : 0, text: reason))
    }
    func report(_ completion: @escaping (String) -> Void) {
        io.async { [self] in
            var state = LT_ICState(), stats = LT_ICReceiveStats()
            let code = LT_ICGetState(handle, &state)
            _ = LT_ICGetReceiveStats(handle, &stats)
            let reasons = fileContextReasons.keys.sorted().map { "\($0)=\(fileContextReasons[$0]!)" }.joined(separator: "\n")
            let text = "原 IPMessenger 内核接入候选\n状态：\(code == 0 ? String(state.state) : "未启动")\n准入：\(stats.admitted)，丢弃：\(stats.dropped)\n最近诊断：\(lastDiagnostic)\n文件连接与请求分类：\n\(reasons.isEmpty ? "暂无记录" : reasons)"
            let details = text + "\n请求定位：" + lastRequestFinding + "\n最近终态：" + lastTransferStop + "\n\n文件传输日志 schema1（side=mac；direction 1发送/0接收）\n运行文件SHA256：" + executableHash + "\n日志保存在 Application Support/LanTrans/Diagnostics/file-transfer.jsonl（滚动保留2份，每份约256KiB）；导出报告含磁盘与内存最近128条（跨启动保留）。\ncategory 0接入/1完整请求/2授权/3拒绝/4正文/5失败/6发送完成/7保存完成/8外层/9编码/10RSA/11CBC/12签名/13字段/14授权条件；101等待发送/102等待保存/103传输中/104发送完成/105保存完成/106取消/107失败/108拒收；201未授权TCP接入（error 1无offer/2正在接收/3端点不符）、202请求未完整时断开（error=errno，0表示对端关闭）。error其他值：1源文件/参数，2本端I/O或连接异常，3请求/协议拒绝，4落盘，5超时，6源改变，7不支持，8忙，9过大，10图片格式；目录错误13条目或路径格式、14提前EOF、15嵌套层数、16重名、18解密、19与预统计总量不符、20名称索引内存预算。均为观察点，不自动归责另一端。context_revoked类别301密钥拒绝/302密钥能力变化/303端点变化/304退出/305过期/306恢复/307能力变化/308资料变化。format 1=v1/CBC、2=IPDict（suite=0不适用）、0=未取得；command/suite为十进制整数，可转十六进制对照Windows。\n" + "category203 timeout snapshot: idle_ms/tick_gap_ms; pending_bytes/output_offset/output_payload; producer_status (0=data,4=waiting,8=end)/producer_ms; socket_writable (0=no,1=yes,2=unavailable); io_flags mask (1=TCP,2=connecting,4=streaming,8=receiving). Not a peer fault attribution.\n" + journal.report
            DispatchQueue.main.async { completion(details) }
        }
    }
    func close() { io.async { [self] in finish(reason: "closed") } }
}
#endif
