import Foundation
import Combine
import CoreGraphics


private enum ConversationClock {
    static let lock=NSLock()
    static var value:UInt64=0
    static func next()->UInt64 {lock.lock();defer {lock.unlock()};value+=1;return value}
}
struct Contact: Identifiable { let id: String; var name: String }
struct ChatMessage: Identifiable {
    var historyRecordID: String? = nil
    let arrival=ConversationClock.next()
    let id: String
    let generation: UInt64
    let packet: UInt32
    let outgoing: Bool
    let text: String
    let date: Date
    var delivery: String
}
struct FileCard: Identifiable {
    let arrival=ConversationClock.next()
    let id: UInt64
    let generation: UInt64
    var name: String
    var total: UInt64
    var completed: UInt64
    var state: UInt32
    let outgoing: Bool
    var image = false
    var directory = false
    var historyRecordID: String? = nil
    var savedLocalPath: String? = nil
    var historyKey: String? = nil
    var previewKey: String { historyKey ?? "\(generation)-\(id)" }
    var date = Date()
    var iconName: String { Self.iconName(name, directory: directory) }
    static func iconName(_ name: String, directory: Bool) -> String {
        if directory { return "Folder" }
        return ["png","jpg","jpeg","gif","bmp","tif","tiff","webp","heic","heif","avif","svg","ico"].contains(URL(fileURLWithPath:name).pathExtension.lowercased()) ? "Image" : "File"
    }
    var failure: Int32
    var binding: FileBinding? = nil
    var active: Bool { state <= 3 }
    static func formatSize(_ bytes: UInt64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(bytes), unit = 0
        while value >= 1024 && unit < units.count - 1 { value /= 1024; unit += 1 }
        return unit == 0 ? "\(bytes) B" : String(format: "%.1f %@", value, units[unit])
    }
    var sizeLabel: String { directory && total == 0 ? (state == 5 ? Self.formatSize(completed) : "总量未知") : Self.formatSize(total) }
    var capacityDetail: String { total == 0 ? "已传输 \(Self.formatSize(completed)) · 总量未知" : "\(Self.formatSize(completed)) / \(Self.formatSize(total))" }
    var percentLabel: String? {
        guard total > 0 && state >= 3 else { return nil }
        return "\(Int(min(100, (Double(completed) / Double(total) * 100).rounded(.down))))%"
    }
    var progressDetail: String {
        if total == 0 { return "已传输 \(Self.formatSize(completed))" + (state == 5 ? "" : " · 总量未知") }
        let percent = Int(min(100, (Double(completed) / Double(total) * 100).rounded(.down)))
        return "\(Self.formatSize(completed)) / \(Self.formatSize(total)) · \(percent)%"
    }
    var label: String {
        switch state {
        case 1: return "等待对方接收"
        case 2: return "待选择保存位置"
        case 3: return total > 0 && completed >= total ? (outgoing ? "正在完成发送" : "正在完成保存") : "传输中"
        case 4: return "已发送（无对方落盘确认）"
        case 5: return "已保存"
        case 6: return "已取消"
        case 8: return "已拒绝"
        default:
            return [1:"源文件不可用，需选择普通文件",2:"连接中断或文件流不完整",3:"文件授权或格式校验失败",4:"保存失败：请选择可写位置和未存在的文件名",5:"等待或传输超时，请重新发送",6:"源文件已变化，请重新选择",7:"未协商加密文件能力或本机文件端口不可用",8:"已有文件传输，请先完成或取消",9:"超过首版 64 GiB 上限",10:"图片须为非空 PNG/JPEG/GIF/BMP，且不超过 50 MiB",12:"本次连接已达 4096 份附件，请断开重连",13:"目录条目或路径格式无效",14:"目录流提前结束，未收到完整目录",15:"目录嵌套超过 32 层",16:"目录含重复或规范化后重名的条目",18:"文件流解密失败",19:"目录内容与发送前统计总量不符，请重新选择",20:"目录名称索引内存不足"][failure] ?? "文件传输失败，请重新选择"
        }
    }
}
struct ImagePreviewItem: Identifiable {
    let id: String
    let thumbnail: ImageThumbnail
}
struct PendingAttachment: Identifiable {
    var id: String { url.path }
    let url: URL
    let directory: Bool
    let bytes: Int64?
}
// Persist presentation data only: no transport identities, keys, tickets or contexts.
private struct HistoryRecord: Codable {
    let id: String
    let peer: String
    let name: String
    let date: Date
    let text: String?
    let outgoing: Bool
    let delivery: String?
    let filename: String?
    let total: UInt64?
    let completed: UInt64?
    let state: UInt32?
    let failure: Int32?
    let image: Bool?
    let directory: Bool?
    let savedPath: String?
}
private struct HistoryArchive: Codable {
    let schema: Int
    let records: [HistoryRecord]
}
@MainActor final class ChatModel: ObservableObject {
    @Published private(set) var previews: [String: ImagePreviewItem] = [:]
    @Published private(set) var previewNotes: [String: String] = [:]
    @Published private(set) var fileContextNotice: String?
    @Published var expandedPreview: ImagePreviewItem?
    private var previewOrder: [String] = []
    private(set) var previewBytes = 0
    private var selectionTicket: UUID?
    private var previewTickets: [String: UUID] = [:]
    private var savePaths: [String: URL] = [:]
    private let imageClient: ImagePreviewClient
    @Published var preferences = MacPreferences.load()
    @Published var localDeviceID = "正在读取…"
    var onNotice: ((String,String,Bool) -> Void)?
    func readLocalIdentity() { client.localIdentity { [weak self] value in self?.localDeviceID=value.isEmpty ? "尚未就绪" : value } }
    func savePreferences(_ value: MacPreferences, completion: @escaping (String?) -> Void) {
        var updated=value;updated.displayName=updated.displayName.trimmingCharacters(in:.whitespacesAndNewlines)
        if let error=updated.validationError {completion(error);return}
        do {try FileManager.default.createDirectory(atPath:updated.receiveDirectory,withIntermediateDirectories:true)} catch {completion("无法创建保存目录："+error.localizedDescription);return}
        client.setDisplayName(updated.displayName) { [weak self] code in
            guard let self else{return}
            guard code==0 else {completion("显示名称更新失败，请稍后重试。");return}
            do {let data=try JSONEncoder().encode(updated);UserDefaults.standard.set(data,forKey:MacPreferences.key);self.preferences=updated;completion(nil)} catch {completion(error.localizedDescription)}
        }
    }
    func clearLocalConversation() {
        if let id=displayedContact?.id {conversations[id]=nil;inbox.clearHistory(peer:id)}
        if displayedContact?.id==contact?.id {messages.removeAll();files.removeAll(where:{!$0.active})}
    }
    @Published var files: [FileCard] = []
    @Published private(set) var pendingAttachments: [PendingAttachment] = []
    @Published private(set) var sendingAttachments = false
    private var attachmentSource: FileSourceBinding?
    private var attachmentTransfer: UInt64?
    private var attachmentInFlight: PendingAttachment?
    private var attachmentToken = UUID()
    private var attachmentOfferPending = false
    var attachmentEditingLocked: Bool { sendingAttachments || attachmentOfferPending }
    var canSendComposition: Bool { canSend || (!pendingAttachments.isEmpty && canOfferFile && !sendingAttachments) }
    func stageAttachments(_ urls: [URL], source: FileSourceBinding) {
        guard !attachmentEditingLocked, captureFileSource() == source else { return }
        guard pendingAttachments.isEmpty || attachmentSource == source else { error = "连接已变化，请清空附件后重新添加。"; return }
        var added = pendingAttachments
        for url in urls {
            guard url.isFileURL else { error = "请添加本机文件或文件夹。"; return }
            let path = url.standardizedFileURL
            guard !added.contains(where: { $0.id == path.path }) else { continue }
            do {
                let info = try path.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
                let directory = info.isDirectory == true
                guard !directory || canOfferDirectory else { error = "当前连接不支持文件夹。"; return }
                guard added.count < 100 else { error = "每批最多100项附件。"; return }
                added.append(PendingAttachment(url: path, directory: directory, bytes: directory ? nil : Int64(info.fileSize ?? 0)))
            } catch { self.error = "无法访问附件：" + path.lastPathComponent; return }
        }
        attachmentSource = source; pendingAttachments = added
    }
    func removeAttachment(_ id: String) {
        guard !attachmentEditingLocked else { return }
        pendingAttachments.removeAll { $0.id == id }
        if pendingAttachments.isEmpty { attachmentSource = nil }
    }
    func clearAttachments() {
        guard !attachmentEditingLocked else { return }
        pendingAttachments.removeAll(); attachmentSource = nil
    }
    func pauseAttachments() {
        sendingAttachments = false
    }
    private func interruptAttachmentBatch() {
        // Keep an offered-but-unfinished item before its old context/cards vanish.
        // A completed send is not proof of remote disk save, but must not be requeued.
        if let item = attachmentInFlight {
            let completed = files.contains {
                $0.id == attachmentTransfer && $0.generation == generation && $0.outgoing
                    && ($0.state == 4 || $0.state == 5)
            }
            if !completed, !pendingAttachments.contains(where: { $0.id == item.id }) {
                pendingAttachments.insert(item, at: 0)
            }
        }
        pauseAttachments()
        attachmentToken = UUID(); attachmentOfferPending = false
        attachmentTransfer = nil; attachmentInFlight = nil
        // Retain attachmentSource: a new context must require explicit re-selection.
    }
    func sendComposition() {
        guard canSendComposition else { return }
        if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard canSend else { return }; send()
        }
        guard !pendingAttachments.isEmpty, !sendingAttachments, canOfferFile else { return }
        guard captureFileSource() == attachmentSource else { error = "连接已变化，请清空附件后重新添加。"; return }
        sendingAttachments = true; sendNextAttachment()
    }
    private func sendNextAttachment() {
        guard sendingAttachments, let source = attachmentSource, captureFileSource() == source else { pauseAttachments(); return }
        guard let next = pendingAttachments.first else { pauseAttachments(); attachmentSource = nil; return }
        fileSubmitting = true; attachmentOfferPending = true
        attachmentToken = UUID()
        let token = attachmentToken
        client.offerFile(next.url.path, binding: source) { [weak self] id, code in
            guard let self, token == self.attachmentToken else { return }
            self.attachmentOfferPending = false
            guard code == 0, self.attachmentSource == self.fileSourceForBatch() else {
                self.fileSubmitting = false; self.pauseAttachments(); self.error = "本批附件已暂停，未完成项目仍保留。"; return
            }
            self.attachmentTransfer = id
            self.attachmentInFlight = next
            self.pendingAttachments.removeAll { $0.id == next.id }
            self.advanceAttachmentBatch()
        }
    }
    private func fileSourceForBatch() -> FileSourceBinding? {
        if client.requiresBoundFileSource { return fileSourceBinding }
        return FileSourceBinding(generation: generation, nativeGeneration: 0, peer: contact?.id ?? "")
    }
    private func advanceAttachmentBatch() {
        guard let id = attachmentTransfer,
              let card = files.first(where: { $0.id == id && $0.generation == generation && $0.outgoing }), !card.active else { return }
        guard card.state == 4 || card.state == 5 else {
            if let item = attachmentInFlight, !pendingAttachments.contains(where: { $0.id == item.id }) { pendingAttachments.insert(item, at: 0) }
            attachmentTransfer = nil; attachmentInFlight = nil
            pauseAttachments(); error = "本批附件已暂停，未完成项目仍保留。"; return
        }
        attachmentTransfer = nil; attachmentInFlight = nil
        if sendingAttachments { sendNextAttachment() }
    }
    @Published var fileSupported = false
    @Published var fileSubmitting = false
    @Published var ip = ""
    @Published var draft = ""
    @Published var discoveredContacts: [PresenceContact] = []
    @Published private(set) var unreadByPeer: [String:Int] = [:]
    private var pendingIncomingPeer: String?
    @Published private(set) var viewedContact: Contact?
    private struct ConversationSnapshot {
        let name: String
        let messages: [ChatMessage]
        let files: [FileCard]
    }
    private var conversations: [String:ConversationSnapshot] = [:]
    var displayedContact: Contact? { viewedContact ?? contact }
    var displayedMessages: [ChatMessage] {
        guard let id=displayedContact?.id else {return []}
        return contact?.id==id ? messages : conversations[id]?.messages ?? []
    }
    var displayedFiles: [FileCard] {
        guard let id=displayedContact?.id else {return []}
        let archived=conversations[id]?.files ?? []
        let current=contact?.id==id ? files : []
        let live=Set(current.map(\.arrival))
        var result=archived.filter {!live.contains($0.arrival)} + current
        if client.supportsBackgroundReceive && !discoveredContacts.contains(where:{$0.id==id && $0.online}) {
            for i in result.indices where result[i].active {result[i].state=7;result[i].failure=2;result[i].binding=nil}
        }
        return result
    }
    var viewingConnectedPeer: Bool {
        guard client.supportsBackgroundReceive else {return true}
        guard let shown=displayedContact,shown.id==contact?.id else {return false}
        return discoveredContacts.contains {$0.id==shown.id && $0.online}
    }
    private func rememberConversation() {
        guard let id=contact?.id else {return}
        let live=Set(files.map(\.arrival))
        var history=(conversations[id]?.files ?? []).filter {!live.contains($0.arrival)} + files
        for i in history.indices {if history[i].active {history[i].state=7;history[i].failure=2};history[i].binding=nil;history[i].historyKey="history-\(history[i].arrival)"}
        history=Array(history.suffix(100))
        if conversations[id] == nil && conversations.count>=32 {conversations.removeValue(forKey:conversations.keys.sorted().first!)}
        conversations[id]=ConversationSnapshot(name:contact!.name,messages:messages,files:history)
    }
    @Published var contact: Contact?
    @Published var messages: [ChatMessage] = []
    @Published var status = "未连接"
    @Published var active = false
    @Published private(set) var browsing = false
    @Published private(set) var visible = true
    @Published private(set) var changingVisibility = false
    func setVisible(_ value: Bool) {
        guard !closed, !changingVisibility, visible != value else { return }
        changingVisibility = true
        client.setVisible(value) { [weak self] code in
            guard let self, !self.closed else { return }
            self.changingVisibility = false
            if code == 0 { self.visible = value }
            else { self.error = "在线状态未能切换，请查看诊断详情。" }
        }
    }
    @Published var ready = false
    @Published var error: String?
    @Published var trustOffer: TrustOffer?
    @Published var diagnostics = ""
    @Published var showDiagnostics = false
    private(set) var generation: UInt64 = 0
    private var disconnecting = false
    private var closed = false
    private var outstandingTrust: TrustOffer?
    private enum ConnectionTarget { case browse, manual(String), contact(PresenceContact) }
    private var queuedTarget: ConnectionTarget?
    private var currentSelection: PresenceContact?
    private var selectionRequest: UUID?
    private var automaticOpenSuppressed = false
    private var quitCompletion: (() -> Void)?
    private var pendingRequests: [UInt64: String] = [:]
    private var fileSourceBinding: FileSourceBinding?
    private let historyURL: URL?
    private var historySubscription: AnyCancellable?
    @Published private(set) var historyError: String?
    private var historyWritable = true
    var historyRequiresRebuild: Bool { !historyWritable }
    let inbox:BackgroundInbox
    private let client: SessionClient
    init(client: SessionClient = SessionTransport(), images: ImagePreviewClient = ImagePreviewService(), inboxCache:URL?=nil, historyURL:URL?=nil) {
        self.historyURL=historyURL
        self.inbox=BackgroundInbox(client:client,cache:inboxCache)
        self.imageClient = images
        self.client = client
        client.onEvent = { [weak self] event in self?.apply(event) }
        inbox.onNotice = { [weak self] title,text,file in self?.onNotice?(title,text,file) }
        inbox.onIncoming = { [weak self] peer in self?.receivedFromInbox(peer) }
        restoreHistory()
        if historyURL != nil {
            historySubscription=Publishers.Merge(objectWillChange,inbox.objectWillChange)
                .debounce(for:.milliseconds(300),scheduler:DispatchQueue.main)
                .sink { [weak self] _ in self?.flushHistory() }
        }
    }
    func flushHistory() {
        guard let url=historyURL,historyWritable else {return}
        var records:[HistoryRecord]=[]
        let peers=Set(conversations.keys).union(contact.map{[$0.id]} ?? [])
        for peer in peers {
            let snapshot=conversations[peer]
            let texts=contact?.id==peer ? messages : snapshot?.messages ?? []
            let oldFiles=snapshot?.files ?? [], liveFiles=contact?.id==peer ? files : []
            let liveIDs=Set(liveFiles.map(\.arrival))
            let cards=oldFiles.filter {!liveIDs.contains($0.arrival)}+liveFiles
            // Presentation metadata outlives discovery and carries no authority.
            // Authenticated contact updates take precedence over cached names.
            let name=contact?.id==peer ? contact!.name : snapshot?.name ?? discoveredContacts.first {$0.id==peer}?.name ?? "局域网设备"
            for m in texts {
                records.append(HistoryRecord(id:m.historyRecordID ?? "chat:"+m.id,peer:peer,name:name,date:m.date,text:m.text,outgoing:m.outgoing,delivery:m.delivery,filename:nil,total:nil,completed:nil,state:nil,failure:nil,image:nil,directory:nil,savedPath:nil))
            }
            for f in cards {
                records.append(historyFileRecord(f,peer:peer,name:name,id:f.historyRecordID ?? "file:"+f.previewKey,path:f.savedLocalPath))
            }
        }
        for m in inbox.messages {
            records.append(HistoryRecord(id:"inbox:"+m.id.uuidString,peer:m.peer,name:m.name,date:m.date,text:m.text,outgoing:false,delivery:"已收到",filename:nil,total:nil,completed:nil,state:nil,failure:nil,image:nil,directory:nil,savedPath:nil))
        }
        for f in inbox.attachments {
            guard let peer=f.peer else {continue}
            records.append(historyFileRecord(f.card,peer:peer,name:f.peerName,id:f.card.historyRecordID ?? "inboxfile:"+f.id,path:f.savedURL?.path))
        }
        let valid=records.filter {Self.validPeer($0.peer)}.sorted {$0.date<$1.date}
        let peerLimit=Set(valid.reversed().map(\.peer).reduce(into:[String]()) {if !$0.contains($1) && $0.count<32 {$0.append($1)}})
        var fileCount=0
        var selected=Array(valid.reversed().filter {r in
            guard peerLimit.contains(r.peer) else {return false}
            if r.filename != nil {fileCount+=1;return fileCount<=100}
            return true
        }.prefix(500).reversed())
        do {
            var data=try JSONEncoder().encode(HistoryArchive(schema:1,records:selected))
            while data.count>8*1024*1024 && !selected.isEmpty {
                selected.removeFirst()
                data=try JSONEncoder().encode(HistoryArchive(schema:1,records:selected))
            }
            let fm=FileManager.default
            try fm.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            let parent=try url.deletingLastPathComponent().resourceValues(forKeys:[.isSymbolicLinkKey])
            guard parent.isSymbolicLink != true else {throw CocoaError(.fileWriteNoPermission)}
            var unchanged=false
            if fm.fileExists(atPath:url.path) {
                let values=try url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
                guard values.isRegularFile==true,values.isSymbolicLink != true else {throw CocoaError(.fileWriteNoPermission)}
                unchanged=try Data(contentsOf:url)==data
            }
            if !unchanged {try data.write(to:url,options:[.atomic])}
            try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
            if historyError != nil {historyError=nil}
        } catch {if historyError==nil {historyError="历史记录未能保存："+error.localizedDescription}}
    }
    func rebuildHistoryStorage() {
        guard !historyWritable,let url=historyURL else {return}
        do {
            let values=try url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
            guard values.isRegularFile==true,values.isSymbolicLink != true else {throw CocoaError(.fileWriteNoPermission)}
            let backup=url.deletingLastPathComponent().appendingPathComponent("history-unreadable-"+UUID().uuidString+".json")
            try FileManager.default.moveItem(at:url,to:backup)
            historyWritable=true;historyError=nil
            flushHistory()
        } catch {historyError="无法重建历史记录："+error.localizedDescription}
    }
    private func historyFileRecord(_ f:FileCard,peer:String,name:String,id:String,path:String?)->HistoryRecord {
        HistoryRecord(id:id,peer:peer,name:name,date:f.date,text:nil,outgoing:f.outgoing,delivery:nil,filename:f.name,total:f.total,completed:f.completed,state:f.active ? 7 : f.state,failure:f.active ? 2 : f.failure,image:f.image,directory:f.directory,savedPath:f.state==5 ? path : nil)
    }
    private static func validPeer(_ peer:String)->Bool {
        peer.hasPrefix("LT3-") && peer.utf8.count==68 && peer.dropFirst(4).allSatisfy {$0.isHexDigit}
    }
    private func restoreHistory() {
        guard let url=historyURL,FileManager.default.fileExists(atPath:url.path) else {return}
        do {
            let values=try url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey])
            guard values.isRegularFile==true,values.isSymbolicLink != true,(values.fileSize ?? 0)<=8*1024*1024 else {throw CocoaError(.fileReadCorruptFile)}
            let archive=try JSONDecoder().decode(HistoryArchive.self,from:Data(contentsOf:url))
            guard archive.schema==1,archive.records.count<=500,archive.records.filter({$0.filename != nil}).count<=100,Set(archive.records.map(\.peer)).count<=32 else {throw CocoaError(.fileReadCorruptFile)}
            var seen=Set<String>()
            // Validate the whole document before importing anything.
            for r in archive.records {
                guard Self.validPeer(r.peer),r.id.utf8.count<=512,seen.insert(r.id).inserted,r.name.utf8.count<=512,
                      r.date.timeIntervalSince1970.isFinite,abs(r.date.timeIntervalSinceNow)<200*365*86400,
                      (r.text != nil) != (r.filename != nil) else {throw CocoaError(.fileReadCorruptFile)}
                if let text=r.text {guard text.utf8.count<=16384 else {throw CocoaError(.fileReadCorruptFile)}}
                if let name=r.filename {
                    guard name.utf8.count<=4096,(4...8).contains(r.state ?? 0),let total=r.total,let done=r.completed,total<=64*1024*1024*1024,done<=64*1024*1024*1024 else {throw CocoaError(.fileReadCorruptFile)}
                }
                if let path=r.savedPath {guard path.hasPrefix("/"),path.utf8.count<=4096,!path.utf8.contains(0) else {throw CocoaError(.fileReadCorruptFile)}}
            }
            for r in archive.records {
                if !discoveredContacts.contains(where:{$0.id==r.peer}) {
                    discoveredContacts.append(PresenceContact(id:r.peer,name:r.name,online:false,away:false))
                }
                if let text=r.text {
                    // Restore as ordinary historical text; never emit a live event.
                    let message=ChatMessage(historyRecordID:r.id,id:"restored:"+r.id,generation:0,packet:0,outgoing:r.outgoing,text:text,date:r.date,delivery:r.delivery=="待发" ? "未确认送达" : r.delivery ?? "")
                    let old=conversations[r.peer]
                    conversations[r.peer]=ConversationSnapshot(name:r.name,messages:(old?.messages ?? [])+[message],files:old?.files ?? [])
                } else if let name=r.filename {
                    var card=FileCard(id:UInt64(inbox.attachments.count+1),generation:0,name:name,total:r.total ?? 0,completed:r.completed ?? 0,state:r.state ?? 7,outgoing:r.outgoing,image:r.image ?? false,directory:r.directory ?? false,failure:r.failure ?? 2)
                    card.date=r.date;card.historyRecordID=r.id;card.historyKey="restored:"+r.id;card.savedLocalPath=r.savedPath
                    inbox.restoreHistorical(card,peer:r.peer,name:r.name,path:r.savedPath)
                }
            }
        } catch {
            historyWritable=false
            historyError="历史记录无法读取，原文件已保留，不会覆盖。"
        }
    }
    var draftBytes: Int { draft.utf8.count }
    var canSend: Bool { client.supportsTextSend && viewingConnectedPeer && ready && !disconnecting && draftBytes <= 16384 && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !draft.contains("\0") }
    var supportsDiscovery: Bool { client.supportsDiscovery }
    var canViewContact: Bool { !closed && !disconnecting }
    var canSelectContact: Bool { !closed && !disconnecting && !fileBusy && pendingAttachments.isEmpty && !sendingAttachments }
    func refreshContacts() {
        guard active, supportsDiscovery, !closed else { return }
        client.refreshContacts { [weak self] result in if result != 0 { self?.error = "刷新联系人失败" } }
    }
    func startDiscovery() {
        guard supportsDiscovery, !active, !closed else { return }
        start(.browse)
    }
    func selectContact(_ row: PresenceContact) {
        guard supportsDiscovery, discoveredContacts.contains(row), canViewContact else { return }
        if client.supportsBackgroundReceive {
            guard draft.isEmpty || displayedContact?.id==row.id else {error="请先发送或清空当前草稿，再切换联系人。";return}
            viewedContact=Contact(id:row.id,name:row.name)
            unreadByPeer[row.id]=nil
            if !row.online || !canSelectContact {pendingIncomingPeer=nil;return}
        } else if !row.online || !canSelectContact { return }
        if contact?.id == row.id, ready, let selected = currentSelection,
           selected.address == row.address, selected.port == row.port { unreadByPeer[row.id] = nil; return }
        guard draft.isEmpty else { error = "请先发送或清空当前草稿，再切换联系人。"; return }
        changeTarget(.contact(row))
    }
    private func receivedFromInbox(_ peer: String) {
        guard active, !closed, !disconnecting, !peer.isEmpty else { return }
        if displayedContact?.id == peer { return }
        if unreadByPeer[peer] != nil || unreadByPeer.count < 32 {
            unreadByPeer[peer] = min(999, (unreadByPeer[peer] ?? 0) + 1)
        }
        // Only authenticated business events reach this callback. Resolve the
        // stable peer ID against discovery; never route by a display name/IP.
        if browsing && viewedContact == nil && !automaticOpenSuppressed && currentSelection == nil && contact == nil {
            if pendingIncomingPeer == nil { pendingIncomingPeer = peer }
            openPendingIncoming()
        }
    }
    private func openPendingIncoming() {
        guard browsing, viewedContact == nil, !automaticOpenSuppressed, currentSelection == nil, contact == nil,
              canSelectContact, draft.isEmpty, let peer = pendingIncomingPeer,
              let row = discoveredContacts.first(where: { $0.id == peer && $0.online }) else { return }
        selectContact(row)
    }
    func connectManually() {
        let address = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else { return }
        changeTarget(.manual(address))
    }
    private func changeTarget(_ target: ConnectionTarget) {
        guard canSelectContact else { return }
        guard draft.isEmpty else { error = "请先发送或清空当前草稿，再切换联系人。"; return }
        if active,client.supportsBackgroundReceive,case .contact(let row)=target {
            rememberConversation()
            currentSelection=row;browsing=false;ready=false;contact=nil;messages.removeAll();files.removeAll();clearPreviews();fileSourceBinding=nil;fileSupported=false;pendingRequests.removeAll()
            let request = UUID(), expectedGeneration = generation
            selectionRequest = request
            client.connectContact(row) { [weak self] gen,code in
                guard let self, !self.closed, self.active, !self.disconnecting,
                      self.generation == expectedGeneration, self.selectionRequest == request else { return }
                self.selectionRequest = nil
                if code == 0 && gen == expectedGeneration { self.error = nil }
                else {
                    // A requested selection is not a displayed conversation.
                    // Keep unread content and return to a retryable home page.
                    self.currentSelection = nil; self.contact = nil; self.ready = false
                    self.browsing = true; self.pendingIncomingPeer = nil
                    self.automaticOpenSuppressed = true
                    self.status = "请选择一位在线联系人"
                    self.error = "联系人连接未准备好，请点击联系人重试。"
                }
            }
        }
        else if active { queuedTarget = target; disconnect(preservingTarget: true) }
        else { start(target) }
    }
    func connect() {
        guard !active, !closed else { return }
        start(.manual(ip.trimmingCharacters(in: .whitespacesAndNewlines)))
    }
    private func start(_ target: ConnectionTarget) {
        guard !active, !closed else { return }
        clearPreviews(); fileSourceBinding = nil; generation = 0; fileSupported = false; fileSubmitting = false; error = nil; status = "正在准备连接…"; active = true; ready = false; disconnecting = false
        pendingIncomingPeer = nil; selectionRequest = nil; automaticOpenSuppressed = false
        switch target {
        case .browse: browsing = true; currentSelection = nil; contact = nil; messages.removeAll(); files.removeAll(); pendingRequests.removeAll()
        case .contact(let row):
            browsing = false
            currentSelection = row
            messages.removeAll(); files.removeAll(); pendingRequests.removeAll()
            contact = nil
        case .manual: browsing = false; currentSelection = nil
        }
        let completion: (UInt64, Int32) -> Void = { [weak self] gen, result in
            guard let self, !self.closed else { return }
            if result == 0 { self.generation = gen;self.inbox.start(gen); if self.disconnecting { self.client.disconnect(gen) } }
            else { self.active = false; self.browsing = false; self.status = "连接未开始"; self.error = "无法启动局域网连接，请查看诊断详情。" }
        }
        switch target {
        case .browse: client.browse(completion: completion)
        case .manual(let address): client.connect(address, completion: completion)
        case .contact(let row): client.connectContact(row, completion: completion)
        }
    }
    func disconnect(preservingTarget: Bool = false) {
        guard active else { return }
        selectionRequest = nil
        if !preservingTarget { queuedTarget = nil }
        interruptAttachmentBatch()
        clearPreviews(); fileSourceBinding = nil; fileSubmitting = false; disconnecting = true; ready = false; trustOffer = nil; outstandingTrust = nil; status = "正在断开…"
        client.disconnect(generation)
    }
    func confirm(_ offer: TrustOffer, accept: Bool) {
        guard active, !disconnecting, generation == offer.generation, outstandingTrust?.id == offer.id else { return }
        trustOffer = nil; outstandingTrust = nil; client.trust(offer, accept: accept)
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
            if browsing { status = "正在发现局域网联系人…"; break }
#if LANTRANS_ORIGINAL_CORE
            if e.phase == 8 { status = "原内核接入候选：已确认，发送接线待完成"; break }
#endif
            status = ["正在准备本机身份…", "正在准备密钥…", "正在打开连接…", "正在寻找设备…", "正在交换公钥…", "等待核对公钥", "已连接", "正在断开…"].indices.contains(Int(e.phase)) ? ["正在准备本机身份…", "正在准备密钥…", "正在打开连接…", "正在寻找设备…", "正在交换公钥…", "等待核对公钥", "已连接", "正在断开…"][Int(e.phase)] : "正在连接…"
        case 2:
            if client.supportsBackgroundReceive {
                guard !browsing, currentSelection == nil || currentSelection?.id == e.peerID else { return }
            }
            if let previous = contact, previous.id != e.peerID { fileSourceBinding = nil; fileSupported = false; clearPreviews(); messages.removeAll(); files.removeAll(); pendingRequests.removeAll() }
            if displayedContact == nil || displayedContact?.id==e.peerID {unreadByPeer[e.peerID] = nil}
            pendingIncomingPeer = nil
            if client.supportsBackgroundReceive, contact?.id != e.peerID, let old=conversations[e.peerID] {
                messages=old.messages
            }
            contact = Contact(id: e.peerID, name: e.name.isEmpty ? "未命名设备" : e.name)
            if viewedContact == nil {viewedContact=contact}
        case 3: withdrawFileContext(); ready = false; status = "等待核对公钥"; trustOffer = TrustOffer(generation: e.generation, fingerprint: e.text, peer: contact?.name ?? "指定设备", binding: e.trustBinding); outstandingTrust = trustOffer
        case 4: fileSupported = !client.requiresBoundFileSource && e.exitCode == 1; ready = true; status = "已连接"; error = e.exitCode == -2 ? "文字已连接，但本机文件端口无法打开。请退出占用该端口的旧程序后重连。" : nil
        case 5:
            append(ChatMessage(id: "\(e.generation)-out-\(e.packet)", generation: e.generation, packet: e.packet, outgoing: true, text: e.text, date: Date(), delivery: "待发"))
            if draft == pendingRequests[e.request] { draft = "" }
            pendingRequests[e.request] = nil
        case 6:
            if client.supportsBackgroundReceive,let id=contact?.id,displayedContact?.id != id {receivedFromInbox(id)}
            onNotice?(contact?.name ?? "新消息",e.text,false)
            append(ChatMessage(id: "\(e.generation)-in-\(e.packet)", generation: e.generation, packet: e.packet, outgoing: false, text: e.text, date: Date(), delivery: ""))
        case 7, 8:
            if let index = messages.firstIndex(where: { $0.generation == e.generation && $0.packet == e.packet && $0.outgoing }) { messages[index].delivery = e.kind == 7 ? "送达" : "超时未送达"; if e.kind == 8 && draft.isEmpty { draft = messages[index].text } }
        case 9: error = "消息未发送，请稍后重试。草稿已保留。"; pendingRequests[e.request] = nil
        case 11:
            if let source = fileSourceBinding, source.context != 0, e.fileBinding?.context != source.context { return }
            // Checked-context events require the currently published source.
            // Context zero preserves the separate legacy/test contract.
            if let bound = e.fileBinding, bound.context != 0 {
                guard let source = fileSourceBinding, source.context == bound.context,
                      source.nativeGeneration == bound.nativeGeneration,
                      source.peer == bound.peer, ready else { return }
            }
            if let bound = e.fileBinding {
                guard bound.generation == generation, bound.transfer == e.transfer,
                      bound.nativeGeneration != 0, bound.peer == e.peerID, bound.peer == contact?.id else { return }
            }
            if let old = files.first(where: { $0.generation == e.generation && $0.id == e.transfer }), old.binding != e.fileBinding { return }
            let priorState=files.first(where: { $0.generation==e.generation && $0.id==e.transfer })?.state
            if [UInt32(4),5,6,7,8].contains(e.fileState), priorState != e.fileState { onNotice?("文件传输",e.fileState==5 ? "文件已保存" : e.fileState==4 ? "发送完成（无对方落盘确认）" : "传输未完成",true) }
            fileSubmitting = false
            if let i = files.firstIndex(where: { $0.generation == e.generation && $0.id == e.transfer }) { files[i].state = e.fileState; files[i].total = e.total; files[i].completed = e.completed; files[i].failure = e.exitCode }
            else { files.append(FileCard(id: e.transfer, generation: e.generation, name: e.text.isEmpty ? "所选文件" : e.text, total: e.total, completed: e.completed, state: e.fileState, outgoing: e.direction == 1, image: e.attribute & 0x01000000 != 0, directory: (e.attribute & 255) == 2, failure: e.exitCode, binding: e.fileBinding)); if files.count > 100 { let removed = files.removeFirst(); discardPreview(removed.previewKey) } }
            if let card = files.first(where: { $0.generation == e.generation && $0.id == e.transfer }) {
                if [UInt32(6),7,8].contains(e.fileState) { discardPreview(card.previewKey) }
                if e.fileState == 5, let url = savePaths.removeValue(forKey:card.previewKey) {
                    if let i=files.firstIndex(where:{$0.previewKey==card.previewKey}) {files[i].savedLocalPath=url.path}
                    if card.image {loadSavedImage(card,url:url)}
                }
            }
            advanceAttachmentBatch()
        case 13:
            guard client.requiresBoundFileSource, ready else { return }
            guard let source = e.fileSourceBinding, source.generation == generation,
                  source.nativeGeneration != 0, source.peer.utf8.count == 68, source.peer == contact?.id else {
                withdrawFileContext(); return
            }
            if fileSourceBinding != source {
                withdrawFileContext()
                if source.context != 0 { clearPreviews(); files.removeAll() }
            }
            fileSourceBinding = source; fileSupported = true
        case 12:
            var retained=discoveredContacts.filter {old in !e.contacts.contains {$0.id==old.id}}
            for i in retained.indices {retained[i]=PresenceContact(id:retained[i].id,name:retained[i].name,online:false,away:false,address:retained[i].address,port:retained[i].port)}
            discoveredContacts = Array((e.contacts + retained).prefix(512))
            openPendingIncoming()
            if browsing { status = e.contacts.contains(where: { $0.online }) ? "请选择一位在线联系人" : "正在发现局域网联系人…" }
        case 10:
            rememberConversation()
            interruptAttachmentBatch()
            clearPreviews()
            fileSourceBinding = nil; fileSubmitting = false; fileSupported = false
            for i in files.indices where files[i].generation == e.generation && files[i].active { files[i].state = 6 }
            if queuedTarget == nil { discoveredContacts = [] }
            active = false; ready = false; browsing = false; disconnecting = false; trustOffer = nil; outstandingTrust = nil; status = "已断开"
            for i in messages.indices where messages[i].generation == e.generation && messages[i].delivery == "待发" { messages[i].delivery = "未确认送达" }
            pendingRequests.removeAll()
            if e.exitCode == 1 { status = "连接失败"; error = friendly(e.text) }
            if e.text == "trust_declined" { status = "已拒绝公钥，未建立聊天" }
            if quitCompletion != nil { finishQuit() }
            else if let target = queuedTarget { queuedTarget = nil; start(target) }
        default: break
        }
    }
    private func withdrawFileContext() {
        if client.supportsBackgroundReceive {rememberConversation()}
        interruptAttachmentBatch()
        // Remove old cards before admitting reused transfer IDs in a new context.
        // Captured panels retain their immutable old binding and cannot act anew.
        if fileSourceBinding?.context != nil && fileSourceBinding?.context != 0 {
            if files.contains(where: { $0.active }) { fileContextNotice = "连接信息已变化，原文件传输已终止。请先核对诊断，不要重复发送。" }
            clearPreviews(); files.removeAll()
        }
        fileSourceBinding = nil; fileSupported = false; fileSubmitting = false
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
    var fileBusy: Bool { attachmentOfferPending || fileSubmitting || files.contains { $0.generation == generation && $0.active } }
    var canOfferFile: Bool { viewingConnectedPeer && ready && fileSupported && !disconnecting && !fileBusy }
    var canOfferDirectory: Bool { canOfferFile && client.supportsDirectorySend }
    var canOfferImage: Bool { canOfferFile && client.supportsImageSend }
    func captureFileSource() -> FileSourceBinding? {
        guard viewingConnectedPeer else {return nil}
        guard canOfferFile else { return nil }
        if client.requiresBoundFileSource { return fileSourceBinding }
        return FileSourceBinding(generation: generation, nativeGeneration: 0, peer: contact?.id ?? "")
    }
    func offerSelectedFile(_ path: String, source: FileSourceBinding) {
        guard canOfferFile, source.generation == generation, source.peer == (contact?.id ?? "") else { return }
        guard client.requiresBoundFileSource else { fileAction(1, path: path); return }
        guard source == fileSourceBinding else { return }
        fileSubmitting = true
        client.offerFile(path, binding: source) { [weak self] _, code in
            guard let self, self.generation == source.generation, self.fileSourceBinding == source else { return }
            if code != 0 { self.fileSubmitting = false; self.error = "文件未发送，请检查连接后重试。" }
        }
    }
    func fileAction(_ operation: UInt32, card: FileCard, path: String? = nil) {
        guard card.historyKey == nil, card.generation == generation,
              let current = files.first(where: { $0.id == card.id && $0.generation == card.generation }),
              current.binding == card.binding else { return }
        fileAction(operation, id: card.id, path: path, binding: card.binding)
    }
    func fileAction(_ operation: UInt32, id: UInt64 = 0, path: String? = nil, binding: FileBinding? = nil) {
        guard viewingConnectedPeer, ready, !disconnecting, !closed else { return }
        if operation == 1 { guard !client.requiresBoundFileSource, canOfferFile else { return }; fileSubmitting = true }
        else {
            guard let card = files.first(where: { $0.id == id && $0.generation == generation && $0.active }), card.binding == binding else { return }
            if operation == 2 || operation == 4 { guard card.state == 2, !card.outgoing else { return } }
            else { guard operation == 3 else { return } }
        }
        let key = "\(generation)-\(id)"
        if operation == 2, let path, files.contains(where: { $0.previewKey == key }) { savePaths[key] = URL(fileURLWithPath: path) }
        if operation == 3 || operation == 4 { discardPreview(key) }
        let gen = generation
        let completion: (UInt64, Int32) -> Void = { [weak self] _, code in
            guard let self, !self.closed, self.generation == gen else { return }
            if let binding, binding.context != 0 {
                guard self.fileSourceBinding?.context == binding.context else { return }
            }
            if code != 0 { self.savePaths[key] = nil; self.fileSubmitting = false; self.error = "文件操作未开始，请检查连接后重试。" }
        }
        if let binding {
            if binding.context != 0 {
                guard let source = fileSourceBinding, source.context == binding.context,
                      source.nativeGeneration == binding.nativeGeneration, source.peer == binding.peer else { return }
            }
            client.file(operation, binding: binding, path: path, completion: completion)
        }
        else { client.file(operation, transfer: id, path: path, generation: gen, completion: completion) }
    }
    func captureImageSelection() -> FileSourceBinding? {
        guard canOfferImage, !closed else { return nil }
        return captureFileSource()
    }
    // Immediate programmatic action. Delayed panels must pass their opening snapshot.
    func sendImage(_ url: URL) {
        guard let selection = captureImageSelection() else { return }
        sendImage(url, selection: selection)
    }
    func sendImage(_ url: URL, selection source: FileSourceBinding) {
        guard canOfferImage, !closed, source.generation == generation,
              source.peer == (contact?.id ?? "") else { return }
        guard !client.requiresBoundFileSource || source == fileSourceBinding else { return }
        let gen = source.generation, ticket = UUID()
        selectionTicket = ticket; fileSubmitting = true; error = nil
        imageClient.request(url, expectedName: url.lastPathComponent) { [weak self] result in
            guard let self, !self.closed, self.ready, !self.disconnecting, self.generation == gen, self.selectionTicket == ticket else { return }
            self.selectionTicket = nil
            if self.client.requiresBoundFileSource, source != self.fileSourceBinding { self.fileSubmitting = false; return }
            switch result {
            case .failure(let failure): self.fileSubmitting = false; self.error = failure.message
            case .success(let thumbnail):
                let completion: (UInt64, Int32) -> Void = { [weak self] id, code in
                    guard let self, !self.closed, self.generation == gen, self.ready, !self.disconnecting else { return }
                    if self.client.requiresBoundFileSource, source != self.fileSourceBinding { return }
                    if code == 0 { self.storePreview(thumbnail, key: "\(gen)-\(id)") }
                    else { self.fileSubmitting = false; self.error = "图片未发送，请检查连接后重试。" }
                }
                if self.client.requiresBoundFileSource { self.client.offerImage(url.path, binding: source, completion: completion) }
                else { self.client.file(5, transfer: 0, path: url.path, generation: gen, completion: completion) }
            }
        }
    }
    private func loadSavedImage(_ card: FileCard, url: URL) {
        let key = card.previewKey, ticket = UUID()
        previewTickets[key] = ticket; previewNotes[key] = "文件已保存，正在生成受限预览…"
        imageClient.request(url, expectedName: card.name) { [weak self] result in
            guard let self, !self.closed, self.ready, !self.disconnecting, self.generation == card.generation,
                self.previewTickets[key] == ticket,
                self.files.contains(where: { $0.previewKey == key && $0.state == 5 && $0.image }) else { return }
            self.previewTickets[key] = nil
            switch result {
            case .success(let image): self.storePreview(image, key: key)
            case .failure(let failure): self.previewNotes[key] = "文件已保存；" + failure.message
            }
        }
    }
    private func storePreview(_ thumbnail: ImageThumbnail, key: String) {
        guard thumbnail.cost > 0, thumbnail.cost <= 512 * 512 * 4,
            !files.contains(where: { $0.previewKey == key && [UInt32(6),7,8].contains($0.state) }) else { return }
        discardPreview(key)
        previews[key] = ImagePreviewItem(id: key, thumbnail: thumbnail)
        previewOrder.append(key); previewBytes += thumbnail.cost
        while previewOrder.count > ImagePreviewService.cacheCount || previewBytes > ImagePreviewService.cacheBytes {
            discardPreview(previewOrder[0])
        }
    }
    private func discardPreview(_ key: String) {
        if let item = previews.removeValue(forKey: key) { previewBytes -= item.thumbnail.cost }
        previewOrder.removeAll { $0 == key }
        previewNotes[key] = nil; previewTickets[key] = nil; savePaths[key] = nil
        if expandedPreview?.id == key { expandedPreview = nil }
    }
    private func clearPreviews() {
        imageClient.cancelAll(); selectionTicket = nil; previewTickets.removeAll(); savePaths.removeAll()
        expandedPreview = nil; previews.removeAll(); previewOrder.removeAll(); previewBytes = 0; previewNotes.removeAll()
    }
    func loadDiagnostics() { client.report { [weak self] text in self?.diagnostics = text } }
    func prepareToQuit(_ completion: @escaping () -> Void) {
        guard quitCompletion == nil else { return }
        flushHistory()
        quitCompletion = completion; queuedTarget = nil
        if active {
            disconnect()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.finishQuit() }
        } else { finishQuit() }
    }
    private func finishQuit() {
        guard let completion = quitCompletion else { return }
        quitCompletion = nil; shutdown(); completion()
    }
    func shutdown() {
        flushHistory();historySubscription=nil
        inbox.stop(); clearPreviews(); closed = true; active = false; ready = false; generation = 0; trustOffer = nil; outstandingTrust = nil; client.close() }
}


// Background receive state is owned by the application, never the selected chat.
struct InboxAttachment: Identifiable {
    var card: FileCard
    let peerName: String
    var savedURL: URL?
    var preview: ImageThumbnail?
    var note = ""
    var archivedPeer: String? = nil
    var peer: String? {archivedPeer ?? card.binding?.peer}
    var id: String {card.historyKey ?? "\(card.binding?.peer ?? ""):\(card.binding?.context ?? 0):\(card.id)"}
}
struct InboxMessage: Identifiable {
    let arrival=ConversationClock.next()
    let id=UUID()
    let date=Date()
    let peer: String
    let name: String
    let text: String
}
struct IncomingImagePolicy {
    static let maxBytes: UInt64 = 50 * 1024 * 1024
    static let budget: UInt64 = 256 * 1024 * 1024
    static func allows(_ card: FileCard) -> Bool {
        let name=card.name
        return !card.outgoing && card.image && !card.directory && card.total>0 && card.total<=maxBytes &&
            !name.isEmpty && name.utf8.count<=255 && !["/","\\",":"].contains(where:name.contains) &&
            name != "." && name != ".." && !name.unicodeScalars.contains(where:CharacterSet.controlCharacters.contains) &&
            ["png","jpg","jpeg","gif","bmp"].contains((name as NSString).pathExtension.lowercased())
    }
}
@MainActor final class BackgroundInbox: ObservableObject {
    @Published private(set) var attachments:[InboxAttachment]=[]
    @Published private(set) var messages:[InboxMessage]=[]
    @Published var trustOffer:TrustOffer?
    @Published var error:String?
    var onNotice:((String,String,Bool)->Void)?
    var onIncoming:((String)->Void)?
    private let client:SessionClient
    private let images:ImagePreviewClient
    private let cache:URL
    private var generation:UInt64=0
    private var trustQueue:[TrustOffer]=[]
    private var cacheAttempts=Set<String>()
    private var reserved:[String:UInt64]=[:]
    init(client:SessionClient,images:ImagePreviewClient=ImagePreviewService(),cache:URL?=nil) {
        self.client=client;self.images=images
        self.cache=cache ?? FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("LanTrans/Images",isDirectory:true)
        client.onInboxEvent = { [weak self] event in self?.apply(event) }
    }
    func restoreHistorical(_ card:FileCard,peer:String,name:String,path:String?) {
        attachments.append(InboxAttachment(card:card,peerName:name,savedURL:path.map {URL(fileURLWithPath:$0)},archivedPeer:peer))
        if card.image,card.state==5,let path,FileManager.default.fileExists(atPath:path) {
            let id=card.historyKey
            images.request(URL(fileURLWithPath:path),expectedName:card.name) { [weak self] result in
                guard let self,let index=self.attachments.firstIndex(where:{$0.card.historyKey==id}) else {return}
                if case .success(let preview)=result {
                    self.attachments[index].preview=preview
                    let keep=Set(self.attachments.filter {$0.preview != nil}.suffix(ImagePreviewService.cacheCount).map(\.id))
                    for i in self.attachments.indices where !keep.contains(self.attachments[i].id) {self.attachments[i].preview=nil}
                }
            }
        }
    }
    func clearHistory(peer:String) {
        messages.removeAll {$0.peer==peer}
        attachments.removeAll {$0.peer==peer && !$0.card.active}
    }
    func start(_ gen:UInt64) {generation=gen}
    func stop() {generation=0;trustOffer=nil;trustQueue.removeAll();images.cancelAll();reserved.removeAll()}
    func confirm(_ offer:TrustOffer,accept:Bool) {
        guard generation==offer.generation,trustOffer?.id==offer.id else{return}
        trustOffer=nil;client.trust(offer,accept:accept)
        if !trustQueue.isEmpty {trustOffer=trustQueue.removeFirst()}
    }
    func apply(_ event:SessionEvent) {
        guard generation != 0,event.generation==generation else{return}
        switch event.kind {
        case 20:
            guard let binding=event.trustBinding,binding.background,binding.peer==event.peerID else{return}
            let offer=TrustOffer(generation:generation,fingerprint:event.text,peer:event.name,binding:binding)
            guard trustOffer?.id != offer.id,!trustQueue.contains(where:{$0.id==offer.id}),trustQueue.count<8 else{return}
            if trustOffer==nil {trustOffer=offer}else{trustQueue.append(offer)}
        case 22:
            onNotice?(event.name,event.text,false)
            messages.append(InboxMessage(peer:event.peerID,name:event.name,text:event.text))
            if messages.count>500 {messages.removeFirst()}
            onIncoming?(event.peerID)
        case 23: error=event.text
        case 21:
            guard let binding=event.fileBinding,binding.peer==event.peerID,binding.context != 0,event.direction==0 else{return}
            var card=FileCard(id:event.transfer,generation:event.generation,name:event.text,total:event.total,completed:event.completed,state:event.fileState,outgoing:false,image:event.attribute & 0x01000000 != 0,directory:event.attribute & 255 == 2,failure:event.exitCode,binding:binding)
            let key="\(binding.peer):\(binding.context):\(card.id)"
            cacheAttempts=Set(attachments.map(\.id)).intersection(cacheAttempts)
            let previousState=attachments.first(where:{$0.id==key})?.card.state
            if let i=attachments.firstIndex(where:{$0.id==key}) {
                guard attachments[i].card.binding==binding else{return}
                card=attachments[i].card;card.state=event.fileState;card.completed=event.completed;card.failure=event.exitCode
                attachments[i].card=card
            }else{
                // Never evict active transfers to make room for another offer.
                if attachments.count>=100 {
                    guard let i=attachments.firstIndex(where:{!$0.card.active}) else{return};attachments.remove(at:i)
                }
                attachments.append(InboxAttachment(card:card,peerName:event.name))
            }
            if previousState == nil {onIncoming?(event.peerID)}
            if card.state==2,IncomingImagePolicy.allows(card),!cacheAttempts.contains(key) {autoCache(key)}
            if card.state>=4 {reserved[key]=nil}
            if card.state>=4 && previousState != card.state {onNotice?(event.name,card.state==5 ? "文件已保存" : "传输未完成",true)}
            if card.state==5,let i=attachments.firstIndex(where:{$0.id==key}),let url=attachments[i].savedURL,card.image,attachments[i].preview==nil {
                images.request(url,expectedName:card.name) { [weak self] result in
                    guard let self,self.generation==event.generation,let index=self.attachments.firstIndex(where:{$0.id==key}) else{return}
                    switch result {case .success(let thumbnail):
                        self.attachments[index].preview=thumbnail
                        let keep=Set(self.attachments.filter {$0.preview != nil}.suffix(ImagePreviewService.cacheCount).map(\.id))
                        for i in self.attachments.indices where !keep.contains(self.attachments[i].id) {self.attachments[i].preview=nil}
                    case .failure(let failure):self.attachments[index].note=failure.message}
                }
            }
        default:break
        }
    }
    private func autoCache(_ key:String) {
        guard let item=attachments.first(where:{$0.id==key}),IncomingImagePolicy.allows(item.card) else{return}
        cacheAttempts.insert(key)
        do {
            try FileManager.default.createDirectory(at:cache,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            var used:UInt64=0,count=0
            if let paths=FileManager.default.enumerator(at:cache,includingPropertiesForKeys:[.isRegularFileKey,.fileSizeKey],options:[]) {
                for case let url as URL in paths {
                    count+=1;if count>4096 {throw CocoaError(.fileReadTooLarge)}
                    let values=try url.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey]);if values.isRegularFile==true {used+=UInt64(max(0,values.fileSize ?? 0))}
                }
            }
            let pending=reserved.values.reduce(0,+)
            guard used<=IncomingImagePolicy.budget,pending<=IncomingImagePolicy.budget-used,item.card.total<=IncomingImagePolicy.budget-used-pending else{throw CocoaError(.fileWriteOutOfSpace)}
            let work=cache.appendingPathComponent(UUID().uuidString,isDirectory:true)
            try FileManager.default.createDirectory(at:work,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            reserved[key]=item.card.total
            save(item,to:work.appendingPathComponent(item.card.name))
        }catch{if let i=attachments.firstIndex(where:{$0.id==key}) {attachments[i].note="自动缓存未开始，请手动选择保存位置。"}}
    }
    func save(_ item:InboxAttachment,to url:URL) {
        guard item.card.state==2,let current=attachments.first(where:{$0.id==item.id}),current.card.state==2,current.card.binding==item.card.binding,let binding=item.card.binding else{return}
        guard !FileManager.default.fileExists(atPath:url.path) else {error="目标已存在，请选择新位置。";return}
        error=nil
        if let i=attachments.firstIndex(where:{$0.id==item.id}) {attachments[i].savedURL=url}
        client.inboxFile(2,binding:binding,path:url.path) { [weak self] code in
            guard let self,self.generation==binding.generation else{return}
            if code != 0 {self.reserved[item.id]=nil;if let i=self.attachments.firstIndex(where:{$0.id==item.id}) {self.attachments[i].savedURL=nil};self.error="接收未开始，请检查对端是否在线后重试。"}
        }
    }
    func cancel(_ item:InboxAttachment) {
        guard let binding=item.card.binding,let current=attachments.first(where:{$0.id==item.id}),current.card.active else{return}
        client.inboxFile(current.card.state==2 ? 4 : 3,binding:binding,path:nil) {_ in}
    }
}

// One timeline for the selected conversation and background arrivals. Updates
// retain the original card date; source prefix keeps row identities disjoint.
enum ConversationEntry:Identifiable {
    case message(ChatMessage), file(FileCard), inboxMessage(InboxMessage), inboxFile(InboxAttachment)
    var id:String {switch self {case .message(let m):return "chat:"+m.id;case .file(let f):return "file:"+f.previewKey;case .inboxMessage(let m):return "inbox:"+m.id.uuidString;case .inboxFile(let f):return "inboxfile:"+f.id}}
    var date:Date {switch self {case .message(let m):return m.date;case .file(let f):return f.date;case .inboxMessage(let m):return m.date;case .inboxFile(let f):return f.card.date}}
    var arrival:UInt64 {switch self {case .message(let m):return m.arrival;case .file(let f):return f.arrival;case .inboxMessage(let m):return m.arrival;case .inboxFile(let f):return f.card.arrival}}
    static func ordered(messages:[ChatMessage],files:[FileCard],inboxMessages:[InboxMessage],inboxFiles:[InboxAttachment],peer:String?)->[Self] {
        let all=messages.map(Self.message)+files.map(Self.file)+inboxMessages.filter{peer==nil || $0.peer==peer}.map(Self.inboxMessage)+inboxFiles.filter{peer==nil || $0.peer==peer}.map(Self.inboxFile)
        return all.enumerated().sorted { $0.element.date==$1.element.date ? $0.element.arrival<$1.element.arrival : $0.element.date<$1.element.date }.map(\.element)
    }
}
