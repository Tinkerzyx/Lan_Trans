import AppKit

private final class IdleClient: SessionClient {
    var onEvent: ((SessionEvent) -> Void)?
    let reportURL = URL(fileURLWithPath: "/unused")
    var closed = false
    func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) {}
    func disconnect(_ generation: UInt64) {}
    func trust(_ generation: UInt64, accept: Bool) {}
    func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) {}
    func report(_ completion: @escaping (String) -> Void) { completion("") }
    func close() { closed = true }
}

@main struct MenuBarLifecycleTests {
    @MainActor static func main() {
        let app = NSApplication.shared
        let client = IdleClient()
        let model = ChatModel(client: client)
        model.preferences.closeToTray = true
        model.draft = "keep this draft"
        let owner = Lifecycle()
        owner.model = model
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        owner.mainWindow = window
        owner.configureTray()
        owner.showWindow()
        precondition(app.activationPolicy() == .regular && window.isVisible)
        owner.closeMainWindow()
        precondition(app.activationPolicy() == .accessory && !window.isVisible)
        precondition(!client.closed && model.draft == "keep this draft")
        precondition(!owner.applicationShouldTerminateAfterLastWindowClosed(app))
        owner.showWindow()
        precondition(app.activationPolicy() == .regular && window.isVisible)
        precondition(owner.mainWindow === window && owner.model === model)
        precondition(!owner.windowShouldClose(window))
        precondition(app.activationPolicy() == .accessory && !window.isVisible)
        model.preferences.closeToTray = false
        owner.configureTray()
        precondition(app.activationPolicy() == .regular && window.isVisible)
        precondition(owner.windowShouldClose(window))
        precondition(owner.applicationShouldTerminateAfterLastWindowClosed(app))
        window.close()
        print("PASS menu-bar close hides Dock/window, reopen restores same window/model/draft, disabled residency restores Dock; transport not closed")
    }
}
