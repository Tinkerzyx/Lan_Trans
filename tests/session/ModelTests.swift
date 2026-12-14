import Foundation
final class FakeClient: SessionClient {
 var supportsBackgroundReceive = false
 var requiresBoundFileSource = false
 var inboxResult:Int32=0
 var inboxCalls=0
 func inboxFile(_ operation:UInt32,binding:FileBinding,path:String?,completion:@escaping(Int32)->Void) {inboxCalls+=1;completion(inboxResult)}
 var onEvent: ((SessionEvent) -> Void)?
 let reportURL = URL(fileURLWithPath: "/synthetic-report")
 var completion: ((UInt64, Int32) -> Void)?
 var disconnected: [UInt64] = [], trusted: [UInt64] = []
 var sendResult: Int32 = 0
 var fileCalls: [UInt32] = []
 var supportsDiscovery: Bool { true }
 var browseCalls = 0
 var selectedContacts: [PresenceContact] = []
 var visibilityResult: Int32 = 0
 func setVisible(_ visible: Bool, completion: @escaping (Int32) -> Void) { completion(visibilityResult) }
 func browse(completion: @escaping (UInt64, Int32) -> Void) { browseCalls += 1; self.completion = completion }
 func connectContact(_ contact: PresenceContact, completion: @escaping (UInt64, Int32) -> Void) { selectedContacts.append(contact); self.completion = completion }
 func file(_ operation: UInt32, transfer: UInt64, path: String?, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) {fileCalls.append(operation);completion(77,0)}
 func connect(_ ip: String, completion: @escaping (UInt64, Int32) -> Void) { self.completion = completion }
 func disconnect(_ generation: UInt64) { disconnected.append(generation) }
 func trust(_ generation: UInt64, accept: Bool) { trusted.append(generation) }
 func send(_ text: String, generation: UInt64, completion: @escaping (UInt64, Int32) -> Void) { completion(1, sendResult) }
 func report(_ completion: @escaping (String) -> Void) { completion("synthetic counts") }
 func close() {}
}
@main struct ModelTests {
 @MainActor static func main() {
  let inboxClient=FakeClient(),background=BackgroundInbox(client:FakeClient())
  _=background
  let inboxModel=BackgroundInbox(client:inboxClient)
  inboxModel.start(1)
  let inboxBinding=FileBinding(generation:1,nativeGeneration:1,peer:"peer",transfer:1,context:1)
  inboxModel.apply(SessionEvent(fileBinding:inboxBinding,generation:1,kind:21,text:"ordinary.bin",peerID:"peer",transfer:1,total:1,fileState:2))
  let pending=inboxModel.attachments[0]
  let temporary=FileManager.default.temporaryDirectory.appendingPathComponent("inbox-error-"+UUID().uuidString)
  try! Data("original".utf8).write(to:temporary)
  defer {try? FileManager.default.removeItem(at:temporary)}
  inboxModel.save(pending,to:temporary)
  precondition(inboxModel.error?.contains("目标已存在")==true && inboxClient.inboxCalls==0)
  precondition(try! Data(contentsOf:temporary)==Data("original".utf8))
  inboxClient.inboxResult=5
  let fresh=temporary.appendingPathExtension("new")
  inboxModel.save(pending,to:fresh)
  precondition(inboxModel.error?.contains("接收未开始")==true && inboxClient.inboxCalls==1 && inboxModel.attachments[0].savedURL==nil)
  inboxClient.inboxResult=0;inboxModel.save(pending,to:fresh)
  precondition(inboxModel.error==nil && inboxClient.inboxCalls==2 && inboxModel.attachments[0].savedURL==fresh)
  inboxModel.apply(SessionEvent(generation:1,kind:23,text:"设备信任未建立，请重试。"))
  precondition(inboxModel.error?.contains("信任未建立")==true)
  print("PASS inbox errors: no-overwrite visible error, failed command clears target, retry clears error, trust failure published")
  let timelinePeer="timeline-peer"
  let f1=FileCard(id:901,generation:1,name:"first",total:1,completed:0,state:2,outgoing:false,failure:0,binding:FileBinding(generation:1,nativeGeneration:1,peer:timelinePeer,transfer:901,context:1))
  let t2=InboxMessage(peer:timelinePeer,name:"peer",text:"second")
  let f3=FileCard(id:903,generation:1,name:"third",total:1,completed:0,state:2,outgoing:false,failure:0,binding:FileBinding(generation:1,nativeGeneration:1,peer:timelinePeer,transfer:903,context:1))
  let outgoing=ChatMessage(id:"fourth",generation:1,packet:4,outgoing:true,text:"fourth",date:Date(),delivery:"送达")
  let t5=InboxMessage(peer:timelinePeer,name:"peer",text:"fifth")
  let timeline=ConversationEntry.ordered(messages:[outgoing],files:[],inboxMessages:[t2,t5],inboxFiles:[InboxAttachment(card:f1,peerName:"peer"),InboxAttachment(card:f3,peerName:"peer")],peer:timelinePeer)
  precondition(timeline.count==5 && timeline.map(\.date)==[f1.date,t2.date,f3.date,outgoing.date,t5.date])
  precondition(timeline.map(\.id)==[ConversationEntry.inboxFile(InboxAttachment(card:f1,peerName:"peer")).id,ConversationEntry.inboxMessage(t2).id,ConversationEntry.inboxFile(InboxAttachment(card:f3,peerName:"peer")).id,ConversationEntry.message(outgoing).id,ConversationEntry.inboxMessage(t5).id])
  precondition(ConversationEntry.ordered(messages:[],files:[],inboxMessages:[t2],inboxFiles:[],peer:"other").isEmpty)
  var updated=f1;updated.state=5;updated.completed=1;precondition(updated.date==f1.date)
  print("PASS chronological F1/T2/F3 before selection + outgoing/T5 interleave, peer filter and card date retention")
  for mode in 0...2 {
   for transfer in [false,true] {
    for messages in [false,true] {
     for transfers in [false,true] {
      var p=MacPreferences();p.notificationMode=mode;p.messageNotifications=messages;p.transferNotifications=transfers
      let decision=p.notificationDecision(transfer:transfer)
      let enabled=transfer ? transfers : messages
      precondition(decision.showConversation == (enabled && mode != 0))
      precondition(decision.requestBanner == (enabled && !(mode == 1 && transfer)))
     }
    }
   }
  }
  print("PASS notification policy: 24 cases modes0/1/2 x chat/transfer x both toggles; mode1 banners chat only")
  let suite="LanTrans.Settings.Tests."+UUID().uuidString
  let defaults=UserDefaults(suiteName:suite)!
  defer {defaults.removePersistentDomain(forName:suite)}
  let initial=MacPreferences.load(defaults)
  precondition(initial.closeToTray && initial.messageNotifications && initial.askDirectory && !initial.showPreview)
  var settings=initial;settings.displayName="Mac 测试名称";settings.closeToTray=false;settings.notificationMode=2;settings.askDirectory=false
  defaults.set(try! JSONEncoder().encode(settings),forKey:MacPreferences.key)
  precondition(MacPreferences.load(defaults)==settings)
  settings.displayName=String(repeating:"中",count:27);precondition(settings.validationError != nil)
  settings.displayName="bad\nname";precondition(settings.validationError != nil)
  settings.displayName="valid";settings.receiveDirectory="relative";precondition(settings.validationError != nil)
  defaults.set(try! JSONEncoder().encode(settings),forKey:MacPreferences.key)
  precondition(MacPreferences.load(defaults)==initial)
  print("PASS settings isolated persistence, defaults, UTF-8/control/path validation, corrupt preference fallback")
  precondition(FileCard.iconName("folder.png",directory:true)=="Folder")
  precondition(FileCard.iconName("README",directory:false)=="File")
  precondition(FileCard.iconName("photo.JPEG",directory:false)=="Image")
  let ordinaryImage=FileCard(id:1,generation:1,name:"photo.png",total:1,completed:1,state:4,outgoing:true,failure:0)
  precondition(ordinaryImage.iconName=="Image" && !ordinaryImage.image)

  precondition(FileCard.formatSize(1024)=="1.0 KB" && FileCard.formatSize(1048576)=="1.0 MB")
  var completeBytes=FileCard(id:1,generation:1,name:"fixture",total:1048576,completed:1048576,state:3,outgoing:false,directory:true,failure:0)
  precondition(completeBytes.progressDetail=="1.0 MB / 1.0 MB · 100%" && completeBytes.label=="正在完成保存")
  precondition(completeBytes.capacityDetail=="1.0 MB / 1.0 MB" && completeBytes.percentLabel=="100%")
  completeBytes.state=7;completeBytes.failure=5;precondition(completeBytes.label != "已保存")
  completeBytes.state=5;precondition(completeBytes.label=="已保存")
  completeBytes.total=0;completeBytes.state=3;precondition(completeBytes.progressDetail.contains("总量未知") && !completeBytes.progressDetail.contains("%"))

  let c=FakeClient(),m=ChatModel(client: FakeClient())
  _=m
  let model=ChatModel(client:c);model.ip="127.0.0.1";model.connect();model.disconnect();c.completion?(1,0)
  precondition(c.disconnected.last==1)
  model.apply(SessionEvent(generation:1,kind:10));model.connect();c.completion?(2,0)
  model.apply(SessionEvent(generation:1,kind:4));precondition(!model.ready)
  model.apply(SessionEvent(generation:2,kind:2,peerID:"test-device",name:"original"))
  model.apply(SessionEvent(generation:2,kind:2,peerID:"test-device",name:"renamed"));precondition(model.contact?.id=="test-device"&&model.contact?.name=="renamed")
  model.apply(SessionEvent(generation:2,kind:3,text:String(repeating:"a",count:64)))
  let offer=model.trustOffer!;model.disconnect();model.confirm(offer,accept:true);precondition(c.trusted.isEmpty)
  model.apply(SessionEvent(generation:2,kind:10));model.connect();c.completion?(3,0);model.apply(SessionEvent(generation:3,kind:4))
  model.draft="  \n";precondition(!model.canSend)
  model.draft=String(repeating:"a",count:16385);precondition(!model.canSend)
  model.draft="中文 👋\nsecond line";c.sendResult=1;model.send();precondition(!model.draft.isEmpty)
  c.sendResult=0;model.send();model.apply(SessionEvent(generation:3,kind:5,packet:9,request:1,text:model.draft));precondition(model.draft.isEmpty&&model.messages.last?.delivery=="待发")
  model.apply(SessionEvent(generation:2,kind:7,packet:9));precondition(model.messages.last?.delivery=="待发")
  model.apply(SessionEvent(generation:3,kind:7,packet:9));precondition(model.messages.last?.delivery=="送达")
  model.draft="failed draft";model.send();model.apply(SessionEvent(generation:3,kind:5,packet:10,request:1,text:model.draft));model.apply(SessionEvent(generation:3,kind:8,packet:10));precondition(model.draft=="failed draft")
  for i in 0..<600 { model.apply(SessionEvent(generation:3,kind:6,packet:UInt32(i+1),text:"synthetic")) }
  precondition(model.messages.count==500)
  model.apply(SessionEvent(generation:3,kind:4,exitCode:1));precondition(model.canOfferFile)
  model.fileAction(1,path:"/synthetic/source");precondition(model.fileSubmitting && !model.canOfferFile)
  model.apply(SessionEvent(generation:3,kind:11,text:"source",transfer:77,total:65537,fileState:1,direction:1));precondition(model.fileBusy)
  model.apply(SessionEvent(generation:2,kind:11,transfer:77,completed:65537,fileState:4));precondition(model.files.last?.state==1)
  model.fileAction(3,id:77);precondition(c.fileCalls==[1,3]);model.apply(SessionEvent(generation:3,kind:11,transfer:77,fileState:6));precondition(model.canOfferFile)
  model.apply(SessionEvent(generation:3,kind:11,text:"in",transfer:88,total:17,fileState:2));precondition(!model.canOfferFile)
  // Dismissing the native save panel never calls fileAction: offer stays pending.
  precondition(c.fileCalls==[1,3] && model.files.last?.state==2)
  model.fileAction(2,id:88,path:"/synthetic/new-target");model.apply(SessionEvent(generation:3,kind:11,transfer:88,total:17,completed:5,fileState:3));precondition(model.files.last?.completed==5)
  model.apply(SessionEvent(generation:3,kind:11,exitCode:2,transfer:88,fileState:7));precondition(model.canOfferFile && model.files.last?.state==7)
  var completed=false;model.prepareToQuit {completed=true};precondition(!completed);model.apply(SessionEvent(generation:3,kind:10));precondition(completed && !model.active)
  c.completion?(9,0);model.apply(SessionEvent(generation:9,kind:4));precondition(!model.active && !model.ready)
  print("PASS Swift model main-thread stages, drafts, identity/name distinction, bounded messages and stale generation/trust isolation")
  let discovery=FakeClient(), contacts=ChatModel(client:FakeClient())
  _=contacts
  let browser=ChatModel(client:discovery)
  precondition(browser.visible)
  browser.setVisible(false);precondition(!browser.visible && !browser.changingVisibility)
  discovery.visibilityResult=5;browser.setVisible(true);precondition(!browser.visible && browser.error != nil)
  discovery.visibilityResult=0;browser.setVisible(true);precondition(browser.visible)
  browser.startDiscovery();browser.startDiscovery();precondition(discovery.browseCalls==1)
  discovery.completion?(20,0)
  let a=PresenceContact(id:"LT3-"+String(repeating:"a",count:64),name:"same name",online:true,away:false,address:"192.0.2.1")
  let b=PresenceContact(id:"LT3-"+String(repeating:"b",count:64),name:"same name",online:true,away:false,address:"192.0.2.2")
  let offline=PresenceContact(id:"offline",name:"offline",online:false,away:false,address:"192.0.2.3")
  let autoClient=FakeClient();autoClient.supportsBackgroundReceive=true
  let autoModel=ChatModel(client:autoClient);autoModel.startDiscovery();autoClient.completion?(70,0)
  autoModel.inbox.apply(SessionEvent(generation:69,kind:22,text:"stale",peerID:b.id))
  precondition(autoModel.unreadByPeer.isEmpty)
  autoModel.inbox.apply(SessionEvent(generation:70,kind:22,text:"arrived before presence snapshot",peerID:b.id))
  precondition(autoClient.selectedContacts.isEmpty && autoModel.unreadByPeer[b.id]==1)
  autoModel.apply(SessionEvent(contacts:[a,b],generation:70,kind:12))
  precondition(autoClient.selectedContacts==[b] && autoClient.disconnected.isEmpty && autoModel.generation==70 && autoModel.unreadByPeer[b.id]==nil)
  autoClient.completion?(70,0)
  autoModel.apply(SessionEvent(generation:70,kind:2,peerID:b.id,name:b.name));autoModel.apply(SessionEvent(generation:70,kind:4))
  autoModel.draft="keep my draft"
  let incomingBinding=FileBinding(generation:70,nativeGeneration:70,peer:a.id,transfer:801,context:9)
  autoModel.inbox.apply(SessionEvent(fileBinding:incomingBinding,generation:70,kind:21,text:"new.txt",peerID:a.id,transfer:801,total:10,fileState:2))
  autoModel.inbox.apply(SessionEvent(fileBinding:incomingBinding,generation:70,kind:21,text:"new.txt",peerID:a.id,transfer:801,total:10,completed:1,fileState:3))
  autoModel.inbox.apply(SessionEvent(generation:70,kind:22,text:"another sender",peerID:a.id))
  precondition(autoModel.contact?.id==b.id && autoModel.draft=="keep my draft" && autoModel.unreadByPeer[a.id]==2 && autoClient.selectedContacts==[b])
  autoModel.selectContact(a)
  precondition(autoModel.unreadByPeer[a.id]==2 && autoClient.selectedContacts==[b] && autoModel.draft=="keep my draft")
  autoModel.draft="";autoModel.selectContact(a)
  precondition(autoModel.unreadByPeer[a.id]==nil && autoClient.selectedContacts==[b,a] && autoClient.disconnected.isEmpty)
  autoClient.completion?(70,0)
  precondition(autoModel.unreadByPeer[a.id]==nil)
  autoModel.apply(SessionEvent(generation:70,kind:2,peerID:a.id,name:a.name))
  precondition(autoModel.unreadByPeer[a.id]==nil)
  let historyClient=FakeClient();historyClient.supportsBackgroundReceive=true
  let historyModel=ChatModel(client:historyClient);historyModel.startDiscovery();historyClient.completion?(72,0)
  historyModel.apply(SessionEvent(contacts:[a,b],generation:72,kind:12))
  historyModel.selectContact(a);historyClient.completion?(72,0)
  historyModel.apply(SessionEvent(generation:72,kind:2,peerID:a.id,name:a.name));historyModel.apply(SessionEvent(generation:72,kind:4))
  historyModel.apply(SessionEvent(generation:72,kind:6,packet:1,text:"A history"))
  historyModel.files.append(FileCard(id:800,generation:72,name:"saved.txt",total:10,completed:10,state:5,outgoing:false,failure:0))
  historyModel.selectContact(b);let staleOpen=historyClient.completion!
  historyClient.completion?(72,0);historyModel.apply(SessionEvent(generation:72,kind:2,peerID:b.id,name:b.name));historyModel.apply(SessionEvent(generation:72,kind:4))
  historyModel.apply(SessionEvent(generation:72,kind:6,packet:2,text:"B history"))
  var offlineA=a;offlineA=PresenceContact(id:a.id,name:a.name,online:false,away:false,address:a.address)
  historyModel.apply(SessionEvent(contacts:[offlineA,b],generation:72,kind:12))
  let selections=historyClient.selectedContacts.count
  historyModel.selectContact(offlineA)
  precondition(historyModel.displayedContact?.id==a.id && historyModel.displayedMessages.map(\.text)==["A history"] && historyModel.displayedFiles.first?.state==5)
  historyModel.draft="offline draft";precondition(!historyModel.canSend && !historyModel.canOfferFile && historyModel.captureFileSource()==nil)
  precondition(historyClient.selectedContacts.count==selections && historyClient.disconnected.isEmpty && historyModel.generation==72)
  historyModel.apply(SessionEvent(generation:72,kind:6,packet:3,text:"B later"))
  precondition(historyModel.unreadByPeer[b.id]==1 && historyModel.displayedMessages.count==1)
  historyModel.draft="";historyModel.selectContact(b)
  precondition(historyModel.displayedMessages.map(\.text)==["B history","B later"] && historyModel.unreadByPeer[b.id]==nil)
  historyModel.apply(SessionEvent(contacts:[],generation:72,kind:12))
  precondition(historyModel.discoveredContacts.count==2 && historyModel.discoveredContacts.allSatisfy {!$0.online})
  historyModel.selectContact(historyModel.discoveredContacts.first {$0.id==a.id}!)
  precondition(historyModel.displayedMessages.first?.text=="A history")
  historyModel.apply(SessionEvent(contacts:[a,b],generation:72,kind:12));historyModel.selectContact(a)
  let currentOpen=historyClient.completion!;staleOpen(999,1)
  precondition(historyModel.generation==72)
  currentOpen(72,1)
  precondition(historyModel.displayedContact?.id==a.id && historyModel.displayedMessages.first?.text=="A history" && !historyModel.canSend)
  historyClient.requiresBoundFileSource=true
  historyModel.selectContact(a);historyClient.completion?(72,0)
  historyModel.apply(SessionEvent(generation:72,kind:2,peerID:a.id,name:a.name));historyModel.apply(SessionEvent(generation:72,kind:4))
  let historical=historyModel.displayedFiles.first {$0.historyKey != nil}!
  let historyFileCalls=historyClient.fileCalls.count
  historyModel.fileAction(3,card:historical)
  precondition(historyClient.fileCalls.count==historyFileCalls)
  let newSource=FileSourceBinding(generation:72,nativeGeneration:72,peer:a.id,context:55)
  historyModel.apply(SessionEvent(fileSourceBinding:newSource,generation:72,kind:13))
  precondition(historyModel.displayedFiles.contains {$0.name=="saved.txt" && $0.state==5})
  let newBinding=FileBinding(generation:72,nativeGeneration:72,peer:a.id,transfer:800,context:55)
  historyModel.apply(SessionEvent(fileBinding:newBinding,generation:72,kind:11,text:"new.txt",peerID:a.id,transfer:800,total:2,completed:2,fileState:5))
  precondition(historyModel.displayedFiles.count==2 && Set(historyModel.displayedFiles.map(\.previewKey)).count==2)
  print("PASS fresh file context preserves completed historical cards, reused transfer ID has distinct display key, historical action cannot use live authorization")
  print("PASS offline view has no connect/trust/restart, per-peer history preserved, online receive routed while viewing offline, expired discovery retained, failed connection does not hide history")
  let attachmentClient=FakeClient();attachmentClient.supportsBackgroundReceive=true
  let attachmentModel=ChatModel(client:attachmentClient);attachmentModel.startDiscovery();attachmentClient.completion?(71,0)
  attachmentModel.apply(SessionEvent(contacts:[a,b],generation:71,kind:12))
  let firstBinding=FileBinding(generation:71,nativeGeneration:71,peer:a.id,transfer:802,context:10)
  attachmentModel.inbox.apply(SessionEvent(fileBinding:firstBinding,generation:71,kind:21,text:"first.bin",peerID:a.id,transfer:802,total:10,fileState:2))
  precondition(attachmentClient.selectedContacts==[a] && attachmentClient.disconnected.isEmpty && attachmentModel.generation==71)
  print("PASS authenticated text/attachment opens exact peer ID, delayed presence resolves sender, other chat/draft preserved, unread once per item and cleared on selection; no runtime restart")

  browser.apply(SessionEvent(contacts:[a,b,offline],generation:20,kind:12))
  precondition(browser.browsing && !browser.ready && browser.trustOffer==nil && discovery.selectedContacts.isEmpty)
  browser.selectContact(offline)
  var changed=b;changed.address="192.0.2.99";browser.selectContact(changed)
  precondition(discovery.disconnected.isEmpty)
  browser.selectContact(b);precondition(discovery.disconnected==[20])
  browser.apply(SessionEvent(generation:20,kind:10));precondition(discovery.selectedContacts==[b])
  discovery.completion?(21,0)
  browser.apply(SessionEvent(generation:20,kind:3,text:String(repeating:"a",count:64)))
  precondition(browser.trustOffer==nil)
  browser.apply(SessionEvent(generation:21,kind:2,peerID:b.id,name:b.name))
  browser.apply(SessionEvent(generation:21,kind:4,exitCode:1))
  browser.apply(SessionEvent(contacts:[a,b],generation:21,kind:12))
  browser.selectContact(b);precondition(discovery.disconnected==[20],"Selecting the current endpoint must be a no-op")
  browser.apply(SessionEvent(generation:21,kind:11,text:"pending",transfer:90,total:17,fileState:2))
  browser.selectContact(a);precondition(discovery.disconnected==[20],"Active transfer must not switch recipients")
  browser.apply(SessionEvent(generation:21,kind:11,transfer:90,fileState:6))
  browser.draft="keep this draft";browser.selectContact(a)
  precondition(discovery.disconnected==[20] && browser.draft=="keep this draft")
  browser.draft="";browser.selectContact(a);browser.apply(SessionEvent(generation:21,kind:10))
  precondition(discovery.selectedContacts==[b,a] && browser.files.isEmpty)
  discovery.completion?(22,0)
  browser.apply(SessionEvent(generation:21,kind:11,transfer:90,fileState:5));precondition(browser.files.isEmpty)
  browser.apply(SessionEvent(generation:22,kind:2,peerID:a.id,name:a.name))
  browser.apply(SessionEvent(generation:22,kind:4))
  var moved=a;moved.address="192.0.2.9"
  browser.apply(SessionEvent(contacts:[moved,b],generation:22,kind:12))
  browser.selectContact(moved)
  precondition(discovery.disconnected.last==22,"Same identity at a changed endpoint must reconnect")
  var quit=false;browser.prepareToQuit {quit=true};browser.apply(SessionEvent(generation:22,kind:10))
  precondition(quit && discovery.selectedContacts==[b,a],"Quitting must cancel a queued contact switch")
  print("PASS discovery requires selection; exact rows/offline, busy/draft guards, old-generation isolation and queued-switch quit")
 }
}
