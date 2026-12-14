import Foundation
@main struct ConcurrentInbox {
 @MainActor static func wait(_ label:String,_ condition:()->Bool) {
  let end=Date().addingTimeInterval(25)
  while Date()<end && !condition() {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
  precondition(condition(),label)
 }
 @MainActor static func main() {
  let args=ProcessInfo.processInfo.arguments
  let root=URL(fileURLWithPath:args[args.firstIndex(of:"--root")!+1])
  let client=SessionTransport();client.testBackgroundReceive();client.testAutomaticTrust(true)
  let model=ChatModel(client:client,inboxCache:root.appendingPathComponent("cache"))
  model.startDiscovery();wait("start") {model.generation != 0}
  let generation=model.generation
  for _ in 0..<2 {
   wait("consent from independent device") {model.inbox.trustOffer != nil}
   model.inbox.confirm(model.inbox.trustOffer!,accept:true)
  }
  wait("two simultaneous TCP bodies") {model.inbox.attachments.filter {$0.card.state==3}.count==2}
  precondition(model.contact != nil && model.inbox.attachments.contains {$0.card.binding?.peer==model.contact?.id})
  let opened=model.contact!.id
  precondition(model.unreadByPeer.values.reduce(0,+)==1)
  try! Data().write(to:root.appendingPathComponent("both-active"))
  wait("two complete image bodies") {model.inbox.attachments.filter {$0.card.state==5}.count==2}
  for item in model.inbox.attachments {
   precondition(try! Data(contentsOf:item.savedURL!)==Data(contentsOf:root.appendingPathComponent(item.card.name)))
  }
  precondition(model.contact?.id==opened && model.unreadByPeer.values.reduce(0,+)==1)
  try! Data().write(to:root.appendingPathComponent("move-endpoint"))
  wait("same pinned peer after address change") {model.inbox.attachments.contains {$0.card.name=="moved.bin" && $0.card.state==2}}
  precondition(model.generation==generation && model.inbox.trustOffer==nil && model.contact?.id==opened)
  let moved=model.inbox.attachments.first {$0.card.name=="moved.bin"}!
  model.inbox.save(moved,to:root.appendingPathComponent("moved-saved.bin"))
  wait("body at new authenticated endpoint") {model.inbox.attachments.first {$0.id==moved.id}?.card.state==5}
  precondition(try! Data(contentsOf:root.appendingPathComponent("moved-saved.bin"))==Data("new-endpoint".utf8))
  var done=false;model.prepareToQuit {done=true};wait("Stop joins concurrent workers") {done}
  print("PASS first sender opens automatically, second sender unread without stealing selection; two peer concurrent full encrypted bodies + exact disk bytes; same-runtime endpoint port change reauth without new consent and exact save; Stop")
 }
}
