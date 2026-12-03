import Foundation
final class AttachmentClient: SessionClient {
    var onEvent: ((SessionEvent) -> Void)?
    let reportURL = URL(fileURLWithPath: "/unused")
    var supportsDirectorySend: Bool { true }
    var requiresBoundFileSource = false
    var offers: [String] = []
    var deferOffers = false
    var completions: [(UInt64, Int32) -> Void] = []
    var offerCallbacks: [(UInt64, Int32) -> Void] = []
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) { completion(1, 0) }
    func disconnect(_ generation: UInt64) {}
    func trust(_ generation: UInt64, accept: Bool) {}
    func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) { completion(1, 0) }
    func offerFile(_ path: String, binding: FileSourceBinding, completion: @escaping (UInt64, Int32) -> Void) { offers.append(path); offerCallbacks.append(completion); if deferOffers { completions.append(completion) } else { completion(UInt64(offers.count), 0) } }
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
        func expect(_ condition: Bool, _ label: String, file: StaticString = #file, line: UInt = #line) {
            if !condition {
                print("FAIL \(label): offers=\(client.offers), pending=\(model.pendingAttachments.map { $0.url.absoluteString }), paths=\(model.pendingAttachments.map { $0.id }), expectedFolder=\(folder.absoluteString)")
                fflush(stdout)
            }
            precondition(condition, label, file: file, line: line)
        }
        let directoryWithSlash = URL(fileURLWithPath: folder.path, isDirectory: true)
        let directoryWithoutSlash = URL(fileURLWithPath: folder.path, isDirectory: false)
        precondition(directoryWithSlash != directoryWithoutSlash && directoryWithSlash.path == directoryWithoutSlash.path)
        print("PASS folder URL representations differ while file paths agree: \(directoryWithoutSlash.absoluteString) / \(directoryWithSlash.absoluteString)")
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
        expect(client.offers.count == 3 && model.pendingAttachments.map { $0.id } == [folder.path], "pause retains exactly the unsent folder without another offer")
        model.sendComposition(); precondition(client.offers.count == 4)
        finish(4, state: 7)
        expect(!model.sendingAttachments && model.pendingAttachments.map { $0.id } == [folder.path], "failed folder stays queued and stops batch")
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
        expect(model.pendingAttachments.map { $0.id } == [folder.path] && !model.attachmentEditingLocked, "late offer after pause retains folder and unlocks editing")
        model.sendComposition(); precondition(client.offers.count == 6)
        client.completions[0](5, 0) // late duplicate callback cannot mutate the next offer
        precondition(model.pendingAttachments.count == 1 && model.attachmentEditingLocked)
        model.disconnect(); model.apply(SessionEvent(generation: 1, kind: 10))
        client.completions[1](6, 0)
        precondition(model.pendingAttachments.count == 1 && !model.sendingAttachments)
        // Exercise real nonzero source/context identities, not the legacy zero-context seam.
        for interruption in ["disconnect", "remote-stop", "withdraw"] {
            for completed in [false, true] {
                let c = AttachmentClient(); c.requiresBoundFileSource = true
                let m = ChatModel(client: c), peer = String(repeating: "b", count: 68)
                m.ip = "127.0.0.1"; m.connect()
                m.apply(SessionEvent(generation: 1, kind: 2, peerID: peer, name: "bound fixture"))
                m.apply(SessionEvent(generation: 1, kind: 4))
                let oldSource = FileSourceBinding(generation: 1, nativeGeneration: 77, peer: peer, context: 41)
                m.apply(SessionEvent(fileSourceBinding: oldSource, generation: 1, kind: 13))
                m.stageAttachments([file, folder], source: oldSource); m.sendComposition()
                let binding = FileBinding(generation: 1, nativeGeneration: 77, peer: peer, transfer: 1, context: 41)
                m.apply(SessionEvent(fileBinding: binding, generation: 1, kind: 11, text: "text.txt", peerID: peer, transfer: 1, fileState: 1, direction: 1))
                precondition(c.offers.count == 1 && m.pendingAttachments.map { $0.id } == [folder.path])
                if completed { m.pauseAttachments(); m.apply(SessionEvent(fileBinding: binding, generation: 1, kind: 11, peerID: peer, transfer: 1, fileState: 4, direction: 1)) }
                if interruption == "disconnect" {
                    m.disconnect()
                    // Retention occurs immediately, before the async stop event.
                    precondition(m.pendingAttachments.map { $0.id } == (completed ? [folder.path] : [file.path, folder.path]))
                    m.apply(SessionEvent(generation: 1, kind: 10))
                } else if interruption == "remote-stop" {
                    m.apply(SessionEvent(generation: 1, kind: 10))
                } else {
                    m.apply(SessionEvent(generation: 1, kind: 13)) // invalid source withdraws old context
                }
                let expected = completed ? [folder.path] : [file.path, folder.path]
                precondition(m.pendingAttachments.map { $0.id } == expected, "bound interruption must retain unfinished items exactly once")
                precondition(!m.sendingAttachments && c.offers.count == 1)
                if interruption != "withdraw" {
                    m.connect(); m.apply(SessionEvent(generation: 1, kind: 2, peerID: peer)); m.apply(SessionEvent(generation: 1, kind: 4))
                }
                let replacement = FileSourceBinding(generation: 1, nativeGeneration: 77, peer: peer, context: 42)
                m.apply(SessionEvent(fileSourceBinding: replacement, generation: 1, kind: 13))
                c.offerCallbacks[0](1, 0) // accepted old offer callback cannot alter restored drafts
                m.sendComposition() // old draft binding cannot auto-send on a new context
                m.apply(SessionEvent(fileBinding: binding, generation: 1, kind: 11, peerID: peer, transfer: 1, fileState: 4, direction: 1))
                precondition(c.offers.count == 1 && m.pendingAttachments.map { $0.id } == expected)
                print("PASS bound \(interruption), completed=\(completed): pending=\(expected), old context stays invalid")
            }
        }
        model.clearAttachments()
        model.connect(); model.apply(SessionEvent(generation: 1, kind: 4, exitCode: 1))
        let refreshed = model.captureFileSource()!
        model.stageAttachments([directoryWithSlash, directoryWithoutSlash], source: refreshed)
        precondition(model.pendingAttachments.count == 1 && model.pendingAttachments[0].directory)
        print("PASS folder URL trailing slash variants deduplicate by path and preserve directory type")
        print("PASS async offer completion race, pause/clear guards, duplicate callback isolation and disconnect retention")
        print("PASS attachment staging/dedup/remove, no premature sends, ordered file+folder batch, pause without resend, failure retention and stale binding")
    }
}
