import Foundation
final class AttachmentClient: SessionClient {
    var onEvent: ((SessionEvent) -> Void)?
    let reportURL = URL(fileURLWithPath: "/unused")
    var supportsDirectorySend: Bool { true }
    var offers: [String] = []
    var deferOffers = false
    var completions: [(UInt64, Int32) -> Void] = []
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) { completion(1, 0) }
    func disconnect(_ generation: UInt64) {}
    func trust(_ generation: UInt64, accept: Bool) {}
    func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) { completion(1, 0) }
    func offerFile(_ path: String, binding: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void) { offers.append(path); if deferOffers { completions.append(completion) } else { completion(UInt64(offers.count), 0) } }
    func report(_ completion: @escaping (String) -> Void) { completion("fixture") }
    func close() {}
}
@main struct AttachmentDraftTests {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath: "build/attachment-drafts-" + UUID().uuidString).standardizedFileURL
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("text.txt"), folder = root.appendingPathComponent("目录")
        try Data("synthetic".utf8).write(to: file)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let client = AttachmentClient()
        let model = ChatModel(client: client)
        model.ip = "127.0.0.1"; model.connect()
        model.apply(SessionEvent(generation: 1, kind: 2, peerID: "fixture", name: "fixture"))
        model.apply(SessionEvent(generation: 1, kind: 4, exitCode: 1))
        let source = model.captureFileSource()!
        func finish(_ id: UInt64, state: UInt32 = 4) {
            model.apply(SessionEvent(generation: 1, kind: 11, text: "fixture", transfer: id, total: 9, fileState: state, direction: 1))
        }
        model.stageAttachments([file, file, folder], source: source)
        precondition(model.pendingAttachments.count == 2 && client.offers.isEmpty)
        precondition(!model.canSelectContact && model.canSendComposition)
        model.removeAttachment(folder.path); precondition(model.pendingAttachments.count == 1)
        model.stageAttachments([folder], source: source)
        model.sendComposition()
        precondition(client.offers == [file.path] && model.pendingAttachments.count == 1)
        finish(1, state: 1); precondition(client.offers.count == 1)
        finish(1); precondition(client.offers == [file.path, folder.path])
        finish(2); precondition(!model.sendingAttachments && model.pendingAttachments.isEmpty)
        model.stageAttachments([file, folder], source: source); model.sendComposition()
        model.pauseAttachments(); finish(3)
        precondition(client.offers.count == 3 && model.pendingAttachments.map { $0.url } == [folder])
        model.sendComposition(); precondition(client.offers.count == 4)
        finish(4, state: 7)
        precondition(!model.sendingAttachments && model.pendingAttachments.map { $0.url } == [folder])
        model.clearAttachments(); precondition(model.pendingAttachments.isEmpty)
        let wrong = FileSourceBinding(generation: 99, nativeGeneration: 0, peer: "other")
        model.stageAttachments([file], source: wrong)
        precondition(model.pendingAttachments.isEmpty && client.offers.count == 4)
        client.deferOffers = true
        model.stageAttachments([file, folder], source: source); model.sendComposition()
        precondition(client.offers.count == 5 && model.attachmentEditingLocked)
        model.pauseAttachments(); finish(5)
        model.sendComposition(); model.clearAttachments()
        precondition(client.offers.count == 5 && model.pendingAttachments.count == 2)
        client.completions[0](5, 0)
        precondition(model.pendingAttachments.map { $0.url } == [folder] && !model.attachmentEditingLocked)
        model.sendComposition(); precondition(client.offers.count == 6)
        client.completions[0](5, 0) // late duplicate callback cannot mutate the next offer
        precondition(model.pendingAttachments.count == 1 && model.attachmentEditingLocked)
        model.disconnect(); model.apply(SessionEvent(generation: 1, kind: 10))
        client.completions[1](6, 0)
        precondition(model.pendingAttachments.count == 1 && !model.sendingAttachments)
        print("PASS async offer completion race, pause/clear guards, duplicate callback isolation and disconnect retention")
        print("PASS attachment staging/dedup/remove, no premature sends, ordered file+folder batch, pause without resend, failure retention and stale binding")
    }
}
