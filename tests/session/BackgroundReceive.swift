import Foundation
@main struct BackgroundReceiveTest {
 @MainActor static func spin(_ check:()->Bool,_ label:String,seconds:Double=15) {
  let end=Date().addingTimeInterval(seconds)
  while !check() && Date()<end {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
  precondition(check(),label)
 }
 @MainActor static func main() {
  let args=ProcessInfo.processInfo.arguments
  func arg(_ key:String)->String {args[args.firstIndex(of:key)!+1]}
  let root=URL(fileURLWithPath:arg("--root")),repeatRun=args.contains("--repeat")
  let client=SessionTransport();client.testBackgroundReceive();client.testAutomaticTrust(true)
  let model=ChatModel(client:client,inboxCache:root.appendingPathComponent(repeatRun ? "cache2" : "cache1"))
  model.startDiscovery();spin({model.generation>0 || !model.active},"startup callback"); print("START",model.active,model.generation,model.error ?? "none"); fflush(stdout); precondition(model.active && model.generation>0)
  if args.contains("--reject") || args.contains("--changed-key") {
   if args.contains("--reject") {
    spin({model.inbox.trustOffer != nil},"fresh inbound consent to decline")
    model.inbox.confirm(model.inbox.trustOffer!,accept:false)
   }
   let end=Date().addingTimeInterval(2)
   while Date()<end {RunLoop.current.run(until:Date().addingTimeInterval(0.01));precondition(model.inbox.trustOffer==nil && model.inbox.attachments.isEmpty && model.inbox.messages.isEmpty)}
   var stopped=false;model.prepareToQuit {stopped=true};spin({stopped},"negative inbox quit")
   print("PASS rejected/changed-key inbound has no repeated consent, plaintext delivery or file save")
   return
  }
  if !repeatRun {
   spin({model.inbox.trustOffer != nil},"first inbound consent without selecting any contact")
   precondition(model.contact==nil && !model.ready && model.inbox.attachments.isEmpty)
   try! Data().write(to:root.appendingPathComponent("consent-visible"))
   let until=Date().addingTimeInterval(0.3);while Date()<until {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
   precondition(model.inbox.attachments.isEmpty)
   model.inbox.confirm(model.inbox.trustOffer!,accept:true)
  }
  spin({model.inbox.attachments.contains {$0.card.name=="auto.png" && $0.card.state==5}},"trusted image caches without selected chat",seconds:25)
  let image=model.inbox.attachments.first {$0.card.name=="auto.png"}!
  spin({model.contact?.id==image.card.binding?.peer && model.ready},"authenticated sender conversation opens automatically")
  precondition(image.savedURL != nil)
  precondition(try! Data(contentsOf:image.savedURL!) == Data(contentsOf:root.appendingPathComponent("images/source.png")))
  precondition(model.inbox.trustOffer==nil)
  try! Data().write(to:root.appendingPathComponent("image-done"))
  spin({model.inbox.attachments.contains {$0.card.name=="ordinary.png" && $0.card.state==2}},"ordinary png offer remains manual")
  let ordinary=model.inbox.attachments.first {$0.card.name=="ordinary.png"}!
  precondition(ordinary.savedURL==nil && !ordinary.card.image && model.inbox.trustOffer==nil)
  let until=Date().addingTimeInterval(0.4);while Date()<until {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
  precondition(model.inbox.attachments.first {$0.id==ordinary.id}!.card.state==2)
  try! Data().write(to:root.appendingPathComponent("manual-authorized"))
  model.inbox.save(ordinary,to:root.appendingPathComponent("ordinary-saved.png"))
  spin({model.inbox.attachments.first {$0.id==ordinary.id}?.card.state==3},"background receiving after automatic conversation selection")
  let runtime=model.generation
  guard let sender=model.discoveredContacts.first(where:{$0.online}) else {fatalError("sender absent")}
  model.selectContact(sender)
  spin({model.ready},"select conversation while background TCP body is held")
  precondition(model.generation==runtime && model.inbox.attachments.first {$0.id==ordinary.id}?.card.state==3)
  try! Data().write(to:root.appendingPathComponent("switched-during-receive"))
  spin({model.inbox.attachments.first {$0.id==ordinary.id}?.card.state==5},"manual save after switching conversation")
  precondition(try! Data(contentsOf:root.appendingPathComponent("ordinary-saved.png")) == Data("ordinary-file".utf8))
  try! Data().write(to:root.appendingPathComponent("ordinary-done"))
  spin({model.inbox.attachments.contains {$0.card.directory && $0.card.state==2}},"directory offered")
  let directory=model.inbox.attachments.first {$0.card.directory}!
  precondition(directory.card.directory && directory.savedURL==nil)
  try! Data().write(to:root.appendingPathComponent("directory-authorized"))
  model.inbox.save(directory,to:root.appendingPathComponent("tree"))
  spin({model.inbox.attachments.first {$0.id==directory.id}?.card.state==5},"manual directory save",seconds:30)
  precondition(model.inbox.trustOffer==nil)
  let generation=model.generation
  guard let row=model.discoveredContacts.first(where:{$0.online}) else {fatalError("sender absent")}
  model.selectContact(row)
  spin({model.ready && model.canOfferFile},"prepare outgoing after completed background receive")
  precondition(model.generation==generation)
  let source=model.captureFileSource()!
  model.offerSelectedFile(root.appendingPathComponent("ordinary-saved.png").path,source:source)
  spin({model.files.contains {$0.outgoing && $0.state==1}},"outgoing offer after background completion")
  let offer=model.files.first {$0.outgoing && $0.state==1}!
  model.fileAction(3,card:offer)
  spin({model.files.first {$0.id==offer.id}?.state==6},"outgoing cancel with inbox retained")
  precondition(model.inbox.attachments.contains {$0.card.directory && $0.card.state==5})
  let cached=IncomingImagePolicy.allows(FileCard(id:1,generation:1,name:"folder.png",total:9,completed:0,state:2,outgoing:false,image:true,directory:true,failure:0))
  precondition(!cached)
  var shutdown=false;model.prepareToQuit {shutdown=true};spin({shutdown},"quit with inbox workers joined")
  print("PASS background discovery advertises file support; starts unselected, authenticated sender auto-opens; one-time consent; image auto-cache; ordinary image suffix manual; directory exact receive; "+(repeatRun ? "persisted key no new consent" : "fresh device consent"))
 }
}
