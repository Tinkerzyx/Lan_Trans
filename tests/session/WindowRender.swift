import SwiftUI
import AppKit
final class WindowFixture: SessionClient {
 var supportsBackgroundReceive = false
 var supportsDiscovery: Bool { true }
 var onEvent: ((SessionEvent) -> Void)?
 let reportURL = URL(fileURLWithPath: "/unused-fixture")
 func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) { completion(1,0) }
 func disconnect(_ generation: UInt64) {}
 func trust(_ generation: UInt64, accept: Bool) {}
 func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) { completion(1,0) }
 func report(_ completion: @escaping (String) -> Void) { completion("offline fixture") }
 func close() {}
}
@main struct WindowRender {
 static func stage(_ name: String) {
  FileHandle.standardError.write(Data("WINDOW stage=\(name)\n".utf8))
 }
 @MainActor static func main() throws {
  stage("app-init")
  let app = NSApplication.shared;stage("app-ready")
  stage("icon-load")
  if let icon=NSImage(contentsOfFile:"build/macos-original-core-app/LanTrans.app/Contents/Resources/LanTrans.icns") { app.applicationIconImage=icon }
  stage("activation-policy")
  app.setActivationPolicy(.prohibited)
  // Exercise the real composer without connecting a production transport.
  let editor = MessageComposer.Editor()
  var sends = 0
  editor.sendMessage = { sends += 1 }
  func press(_ flags: NSEvent.ModifierFlags, code: UInt16 = 36) {
   let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: code)!
   editor.keyDown(with: event)
  }
  editor.string = "hello"; editor.setSelectedRange(NSRange(location: 5, length: 0))
  press([]); precondition(sends == 1 && editor.string == "hello")
  press(.control); precondition(sends == 1 && editor.string == "hello\n")
  press([], code: 76); precondition(sends == 2)
  editor.setMarkedText("中文", selectedRange: NSRange(location: 2, length: 0), replacementRange: editor.selectedRange())
  precondition(editor.hasMarkedText()); press([]); precondition(sends == 2)
  print("PASS composer Enter/keypad send, Ctrl+Enter newline, marked composition does not send")
  if let icon = NSImage(contentsOfFile: "assets/PresenceSwitch.png") { _ = icon.setName("PresenceSwitch") }
  stage("fixture-model")
  let fixture=WindowFixture();fixture.supportsBackgroundReceive=CommandLine.arguments.contains("--offline-history")
  let m = ChatModel(client: fixture);m.ip="192.0.2.10";m.connect()
  m.apply(SessionEvent(generation:1,kind:2,peerID:"fixture-device",name:"Windows 资料电脑"))
  let rows = [PresenceContact(id:"fixture-device",name:"Windows 资料电脑",online:true,away:false,address:"192.0.2.10"), PresenceContact(id:"away",name:"设计工作站",online:true,away:true,address:"192.0.2.11"), PresenceContact(id:"offline",name:"会议室",online:false,away:false,address:"192.0.2.12")]
  m.apply(SessionEvent(contacts: rows,generation:1,kind:12))
  precondition(m.discoveredContacts == rows && !m.ready)
  m.apply(SessionEvent(generation:1,kind:3,text:String(repeating:"abcdef01",count:8)))
  let offer=m.trustOffer!;precondition(offer.fingerprint.count==64);m.confirm(offer,accept:true)
  m.apply(SessionEvent(generation:1,kind:4))
  m.draft="中文 👋\n界面验证";m.send();m.apply(SessionEvent(generation:1,kind:5,packet:9,request:1,text:m.draft));m.apply(SessionEvent(generation:1,kind:7,packet:9))
  m.apply(SessionEvent(generation:1,kind:6,packet:8,text:"收到，资料稍后发。"))
  precondition(m.messages.first?.delivery=="送达" && !m.canOfferFile)
  m.files.append(FileCard(id: 42, generation: 1, name: "示例资料.zip", total: 2271714410, completed: 986533192, state: 3, outgoing: true, failure: 0))
  m.files.append(FileCard(id: 43, generation: 1, name: "目录.png", total: 5, completed: 5, state: 5, outgoing: false, directory: true, failure: 0))
  m.files.append(FileCard(id: 44, generation: 1, name: "photo.JPEG", total: 5, completed: 5, state: 4, outgoing: true, failure: 0))
  m.files.append(FileCard(id: 45, generation: 1, name: "README", total: 5, completed: 0, state: 2, outgoing: false, failure: 0))
  if CommandLine.arguments.contains("--inbox-error") {m.inbox.error="目标已存在，请选择新位置。"}
  if CommandLine.arguments.contains("--unread") {
   m.inbox.apply(SessionEvent(generation:1,kind:22,text:"另一台电脑的新消息",peerID:"away",name:"设计工作站"))
   m.inbox.apply(SessionEvent(generation:1,kind:22,text:"第二条消息",peerID:"away",name:"设计工作站"))
   precondition(m.unreadByPeer["away"]==2 && m.contact?.id=="fixture-device")
  }
  if CommandLine.arguments.contains("--offline-history") {
   let offline=rows.map {PresenceContact(id:$0.id,name:$0.name,online:false,away:false,address:$0.address,port:$0.port)}
   m.apply(SessionEvent(contacts:offline,generation:1,kind:12));m.selectContact(offline[0])
   precondition(m.displayedContact?.id=="fixture-device" && !m.canSend && !m.canOfferFile && !m.displayedMessages.isEmpty)
  }
  stage("hosting-view")
  let theme: ColorScheme = CommandLine.arguments.contains("--light") ? .light : .dark
  let view = NSHostingView(rootView: ChatWindow(model:m).environment(\.colorScheme, theme));view.frame=NSRect(x:0,y:0,width:1040,height:720)
  stage("window-create")
  let window=NSWindow(contentRect:view.frame,styleMask:[.titled],backing:.buffered,defer:false);window.isReleasedWhenClosed=false;window.contentView=view
  stage("layout")
  view.layoutSubtreeIfNeeded()
  stage("bitmap-allocation")
  let oneX = CommandLine.arguments.contains("--1x")
  guard let bitmap = oneX ? NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(view.bounds.width),pixelsHigh:Int(view.bounds.height),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0) : view.bitmapImageRepForCachingDisplay(in:view.bounds) else { fatalError("No bitmap") }
  bitmap.size=view.bounds.size
  stage("cache-display")
  view.cacheDisplay(in:view.bounds,to:bitmap)
  stage("png-encode")
  guard let png=bitmap.representation(using:.png,properties:[:]) else {fatalError("No PNG")}
  stage("png-write")
  try png.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
  stage("cleanup")
  window.contentView=nil;window.close();m.shutdown()
  stage("complete")
  print("PASS offline window render: presence states/address, explicit trust model, receipt cards, file disabled; no transport")
 }
}
