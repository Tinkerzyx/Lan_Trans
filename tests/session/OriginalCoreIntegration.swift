import Foundation
final class BoundFileClient: SessionClient {
 var onEvent: ((SessionEvent) -> Void)?
 let reportURL=URL(fileURLWithPath:"/synthetic-bound-report")
 var requiresBoundFileSource:Bool {true}
 var sources:[(String,FileSourceBinding)]=[]
 func offerFile(_ path:String,binding:FileSourceBinding,completion:@escaping(UInt64,Int32)->Void){sources.append((path,binding));completion(78,0)}
 var calls:[(UInt32,FileBinding,String?)]=[]
 func connect(_ ip:String,completion:@escaping(UInt64,Int32)->Void){completion(1,0)}
 func disconnect(_ generation:UInt64){}
 func trust(_ generation:UInt64,accept:Bool){}
 func send(_ text:String,generation:UInt64,completion:@escaping(UInt64,Int32)->Void){completion(0,5)}
 func file(_ op:UInt32,binding:FileBinding,path:String?,completion:@escaping(UInt64,Int32)->Void){calls.append((op,binding,path));completion(binding.transfer,0)}
 func report(_ completion:@escaping(String)->Void){completion("")}
 func close(){}
}
@main struct OriginalCoreIntegration {
 @MainActor static func spin(_ condition: () -> Bool, seconds: TimeInterval = 15, line: UInt = #line) {
  let end = Date().addingTimeInterval(seconds)
  while !condition() && Date() < end { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
  precondition(condition(), "original-core model integration timeout at caller \(line)")
 }
 @MainActor static func main() {
  let journalRoot=URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("lantrans-journal-"+UUID().uuidString)
  let journal=FileTransferJournal(directory:journalRoot)
  for i in 0..<1600 {journal.record("native",["transfer":UInt64(i),"category":8,"command":0xc00062,"suite":0x40100004])}
  precondition(journal.status=="ok" && journal.lines.count==128 && journal.report.contains("1472"))
  for name in ["file-transfer.jsonl","file-transfer.previous.jsonl"] {
   let attributes=try! FileManager.default.attributesOfItem(atPath:journalRoot.appendingPathComponent(name).path)
   precondition((attributes[.size] as! NSNumber).intValue<=266240)
   precondition((attributes[.posixPermissions] as! NSNumber).intValue==0o600)
  }
  let reopenedJournal=FileTransferJournal(directory:journalRoot)
  precondition(reopenedJournal.report.contains("\"transfer\":\"1599\""), "Diagnostic export survives process journal recreation")
  let diskLog=journalRoot.appendingPathComponent("file-transfer.jsonl")
  var injected=try! JSONSerialization.jsonObject(with:Data(journal.lines.last!.utf8)) as! [String:String]
  injected["path"]="never-export-user-path"
  let writer=try! FileHandle(forWritingTo:diskLog);try! writer.seekToEnd();try! writer.write(contentsOf:JSONSerialization.data(withJSONObject:injected));try! writer.write(contentsOf:Data([10]));try! writer.close()
  precondition(!reopenedJournal.report.contains("never-export-user-path"), "Persistent export rejects unknown sensitive fields")
  journal.record("native",["category":203,"idle_ms":10000,"pending_bytes":123,"output_offset":2590,"output_payload":12833,"producer_status":0,"producer_ms":0,"tick_gap_ms":1,"socket_writable":0,"io_flags":5,"send_calls":7,"send_short":2,"drain_updates":3,"send_idle_max_ms":12000,"select_unwritable":5,"tcp_info_known":1,"tcp_send_window":0])
  precondition(FileTransferJournal(directory:journalRoot).report.contains("\"pending_bytes\":\"123\""), "Stall fields survive disk reopen and privacy whitelist")
  precondition(FileTransferJournal(directory:journalRoot).report.contains("\"send_short\":\"2\""), "Sender counters survive disk reopen")
  precondition(FileTransferJournal(directory:journalRoot).report.contains("\"drain_updates\":\"3\""), "Drain liveness counter survives disk reopen")
  let previous=journal.lines.count;journal.record("user-file-name",["path":1]);precondition(journal.lines.count==previous)
  let badRoot=journalRoot.appendingPathComponent("not-directory");try! Data([0]).write(to:badRoot)
  let badJournal=FileTransferJournal(directory:badRoot);badJournal.record("native",["category":8]);precondition(badJournal.status=="directory_unavailable" && badJournal.lines.count==1)
  try! FileManager.default.removeItem(at:journalRoot)

  let fixtureClient=BoundFileClient(), fixtureModel=ChatModel(client:BoundFileClient())
  _=fixtureModel
  let boundModel=ChatModel(client:fixtureClient);boundModel.connect()
  let boundPeer="LT3-"+String(repeating:"b",count:64)
  boundModel.apply(SessionEvent(generation:1,kind:2,peerID:boundPeer))
  boundModel.apply(SessionEvent(generation:1,kind:4))
  let bound=FileBinding(generation:1,nativeGeneration:17,peer:boundPeer,transfer:UInt64.max)
  boundModel.apply(SessionEvent(fileBinding:bound,generation:1,kind:11,peerID:boundPeer,transfer:UInt64.max,total:17,fileState:2,direction:0))
  let displayedCard=boundModel.files.last!
  // No callback on save-panel dismissal; selection must keep the displayed card.
  precondition(fixtureClient.calls.isEmpty)
  boundModel.fileAction(2,id:displayedCard.id,path:"/synthetic/no-binding")
  precondition(fixtureClient.calls.isEmpty,"ID-only action cannot downgrade a bound card")
  boundModel.files[0].binding=FileBinding(generation:1,nativeGeneration:18,peer:boundPeer,transfer:UInt64.max)
  boundModel.fileAction(2,card:displayedCard,path:"/synthetic/stale-panel")
  precondition(fixtureClient.calls.isEmpty)
  boundModel.files[0]=displayedCard
  boundModel.fileAction(2,card:displayedCard,path:"/synthetic/chosen")
  precondition(fixtureClient.calls.count == 1 && fixtureClient.calls[0].0 == 2 && fixtureClient.calls[0].1 == bound && fixtureClient.calls[0].2 == "/synthetic/chosen")
  boundModel.files[0].state=3
  boundModel.fileAction(2,card:displayedCard,path:"/synthetic/already-started")
  boundModel.fileAction(4,card:displayedCard)
  precondition(fixtureClient.calls.count == 1)
  boundModel.fileAction(3,card:displayedCard);precondition(fixtureClient.calls.count == 2 && fixtureClient.calls[1].0 == 3)
  boundModel.files[0].state=5;boundModel.fileAction(3,card:displayedCard)
  let selected=FileSourceBinding(generation:1,nativeGeneration:17,peer:boundPeer)
  boundModel.apply(SessionEvent(fileSourceBinding:selected,generation:1,kind:13))
  precondition(boundModel.captureFileSource() == selected)
  boundModel.fileAction(1,path:"/synthetic/id-only-source");precondition(fixtureClient.sources.isEmpty)
  let replacementSource=FileSourceBinding(generation:1,nativeGeneration:18,peer:boundPeer)
  boundModel.apply(SessionEvent(fileSourceBinding:replacementSource,generation:1,kind:13))
  boundModel.offerSelectedFile("/synthetic/stale-selection",source:selected)
  precondition(fixtureClient.sources.isEmpty)
  boundModel.offerSelectedFile("/synthetic/selected-source",source:boundModel.captureFileSource()!)
  precondition(fixtureClient.sources.count == 1 && fixtureClient.sources[0].1 == replacementSource && fixtureClient.sources[0].0 == "/synthetic/selected-source")
  // Same UI/native generation and same transfer ID, but a new checked context.
  let contextA=FileSourceBinding(generation:1,nativeGeneration:18,peer:boundPeer,context:41)
  boundModel.apply(SessionEvent(fileSourceBinding:contextA,generation:1,kind:13))
  let cardA=FileBinding(generation:1,nativeGeneration:18,peer:boundPeer,transfer:99,context:41)
  boundModel.apply(SessionEvent(fileBinding:cardA,generation:1,kind:11,peerID:boundPeer,transfer:99,total:17,fileState:2))
  let oldPanel=boundModel.files.last!, oldCalls=fixtureClient.calls.count, oldSources=fixtureClient.sources.count
  let contextB=FileSourceBinding(generation:1,nativeGeneration:18,peer:boundPeer,context:42)
  boundModel.apply(SessionEvent(fileSourceBinding:contextB,generation:1,kind:13))
  precondition(boundModel.files.isEmpty && !boundModel.fileSubmitting && boundModel.fileContextNotice != nil)
  // Already queued old event arrives after replacement Ready.
  boundModel.apply(SessionEvent(fileBinding:cardA,generation:1,kind:11,peerID:boundPeer,transfer:99,total:17,fileState:2))
  precondition(boundModel.files.isEmpty)
  let cardB=FileBinding(generation:1,nativeGeneration:18,peer:boundPeer,transfer:99,context:42)
  boundModel.apply(SessionEvent(fileBinding:cardB,generation:1,kind:11,peerID:boundPeer,transfer:99,total:17,fileState:2))
  precondition(boundModel.files.count == 1 && boundModel.files[0].binding == cardB)
  boundModel.fileAction(2,card:oldPanel,path:"/synthetic/old-panel")
  boundModel.offerSelectedFile("/synthetic/old-source",source:contextA)
  precondition(fixtureClient.calls.count == oldCalls && fixtureClient.sources.count == oldSources)
  boundModel.fileAction(4,card:boundModel.files[0]);precondition(fixtureClient.calls.last?.1 == cardB)
  boundModel.apply(SessionEvent(generation:1,kind:13))
  precondition(boundModel.files.isEmpty && !boundModel.fileSupported)
  boundModel.apply(SessionEvent(fileBinding:cardB,generation:1,kind:11,peerID:boundPeer,transfer:99,total:17,fileState:2))
  precondition(boundModel.files.isEmpty)
  print("PASS checked context replacement: reused ID, queued stale event, old source/panel, fresh reject and withdrawal")
  boundModel.disconnect();boundModel.fileAction(2,card:displayedCard,path:"/synthetic/disconnected")
  precondition(fixtureClient.calls.count == oldCalls+1)
  print("PASS displayed-card save authorization, no ID-only downgrade, stale panel/binding/state/disconnect rejection and cancel dispatch; synthetic client")
  let client = SessionTransport()
  let model = ChatModel(client: client); model.ip = "127.0.0.1"
  let args=CommandLine.arguments;let keyPath=args[args.firstIndex(of:"--test-peer-key")!+1]
  let der=try! Data(contentsOf:URL(fileURLWithPath:keyPath))
  for otherPeer in [false,true] {
   model.connect(); spin { model.trustOffer != nil }
   let displayed=model.trustOffer!
   // B is installed on io; main still displays A and cannot receive B yet.
   let replacement=client.testReplaceEndpoint(der,otherPeer:otherPeer)
   precondition(replacement != 0 && replacement != displayed.binding!.ticket)
   model.confirm(displayed,accept:true)
   precondition(client.testCurrentUnconfirmed(),"Old displayed A must never pin/activate B")
   spin { model.trustOffer?.binding?.ticket == replacement }
   precondition(!model.ready);model.confirm(model.trustOffer!,accept:false);spin { !model.active }
  }
  client.testAutomaticTrust(true)
  model.startDiscovery()
  spin { model.discoveredContacts.contains { $0.online } }
  precondition(model.ip == "127.0.0.1" && model.trustOffer == nil && !model.ready && model.browsing)
  let discovered=model.discoveredContacts.first { $0.online }!
  model.selectContact(discovered)
  spin {model.ready}
  precondition(model.trustOffer == nil && model.contact?.id == discovered.id)
  let stale=TrustOffer(generation:model.generation,fingerprint:String(repeating:"0",count:64),peer:discovered.id)
  client.testAutomaticTrust(false)
  print("PASS real core discovery and selected first key automatically cached without a fingerprint dialog")
  spin { model.discoveredContacts.contains { $0.online } }
  model.draft = "Swift 界面模型 👋\n第二行"; model.send()
  spin { model.messages.contains { $0.outgoing && $0.delivery == "送达" } }
  spin { model.messages.contains { !$0.outgoing && $0.text == "独立对端 👋\n第一轮" } }
  precondition(model.draft.isEmpty)
  // Local metadata/card tests use synthetic events, no file enable or file commands.
  let metadata: [String: Any] = ["generation":"17", "transfer":"18446744073709551615", "total":"9007199254740993", "completed":"0", "state":2, "direction":0, "attribute":1, "error":0, "name":"中文 👋.bin"]
  func decode(_ fields: [String:Any], native: UInt64 = 17, peer: String = String(repeating:"a",count:68)) -> SessionEvent? {
    let text=String(data:try! JSONSerialization.data(withJSONObject:fields),encoding:.utf8)!
    return OriginalFileMetadata.event(text,generation:model.generation,nativeGeneration:native,peer:peer)
  }
  var contextual=metadata;contextual["context"]="18446744073709551615"
  let contextJSON=String(data:try! JSONSerialization.data(withJSONObject:contextual),encoding:.utf8)!
  precondition(OriginalFileMetadata.event(contextJSON,generation:1,nativeGeneration:17,peer:boundPeer,expectedContext:UInt64.max)?.fileBinding?.context == UInt64.max)
  for expected:UInt64 in [0,41] {precondition(OriginalFileMetadata.event(contextJSON,generation:1,nativeGeneration:17,peer:boundPeer,expectedContext:expected) == nil)}
  contextual["context"]="1e5"
  precondition(OriginalFileMetadata.event(String(data:try! JSONSerialization.data(withJSONObject:contextual),encoding:.utf8)!,generation:1,nativeGeneration:17,peer:boundPeer,expectedContext:41) == nil)
  let decoded=decode(metadata)!
  precondition(decoded.transfer == UInt64.max && decoded.total == 9007199254740993 && decoded.text == "中文 👋.bin")
  var unknownDirectory=metadata;unknownDirectory["attribute"]=2;unknownDirectory["total"]="0";unknownDirectory["completed"]="123"
  let unknownText=String(data:try! JSONSerialization.data(withJSONObject:unknownDirectory),encoding:.utf8)!
  precondition(OriginalFileMetadata.event(unknownText,generation:1,nativeGeneration:17,peer:boundPeer)?.completed==123)

  precondition(decode(metadata,native:18) == nil && decode(metadata,peer:"short") == nil)
  for (key,value) in [("transfer","18446744073709551616"),("transfer","-1"),("transfer","0"),("total","1e5"),("completed","9007199254740994"),("generation","+17"),("name","bad\0name")] {
    var invalid=metadata;invalid[key]=value;precondition(decode(invalid)==nil)
  }
  for (key,value) in [("state",9),("direction",2),("transfer",77)] {
    var invalid=metadata;invalid[key]=value;precondition(decode(invalid)==nil)
  }
  precondition(OriginalFileMetadata.event(String(repeating:"x",count:32769),generation:1,nativeGeneration:17,peer:String(repeating:"a",count:68)) == nil)
  let count=model.files.count
  model.apply(decoded);precondition(model.files.count == count,"Other peer metadata must not create a card")
  let actualPeer=model.contact!.id
  let pending=decode(metadata,peer:actualPeer)!
  model.apply(pending);precondition(model.files.last?.binding == pending.fileBinding && model.files.last?.id == UInt64.max)
  var terminal=metadata;terminal["state"]=8
  var wrong=decode(terminal,peer:actualPeer)!;wrong.fileBinding=FileBinding(generation:model.generation,nativeGeneration:18,peer:actualPeer,transfer:UInt64.max)
  model.apply(wrong);precondition(model.files.last?.state == 2,"Different native generation cannot update an existing card")
  wrong.fileBinding=nil;model.apply(wrong);precondition(model.files.last?.state == 2)
  var staleFile=decode(terminal,peer:actualPeer)!;staleFile.generation=model.generation+1
  model.apply(staleFile);precondition(model.files.last?.state == 2)
  model.apply(decode(terminal,peer:actualPeer)!);precondition(model.files.last?.state == 8 && !model.fileSupported)
  // Replay unmodified JSON emitted by the real Facade's CoreFileLane during
  // public Offer/Save TCP tests, rather than deriving fixtures from this decoder.
  let fixturePath=ProcessInfo.processInfo.environment["LANTRANS_TEST_FILE_METADATA"]!
  let lines=try! String(contentsOfFile:fixturePath,encoding:.utf8).split(separator:"\n")
  precondition(!lines.isEmpty)
  var savedID:UInt64=0;var nativeBinding:FileBinding?;var sawPending=false,sawProgress=false,sawSaved=false,sawOutgoing=false
  for line in lines {
    let raw=Data(line.utf8)
    let fields=try! JSONSerialization.jsonObject(with:raw) as! [String:Any]
    let native=UInt64(fields["generation"] as! String)!
    let event=OriginalFileMetadata.event(String(line),generation:model.generation,nativeGeneration:native,peer:actualPeer)!
    model.apply(event)
    let card=model.files.first { $0.generation == event.generation && $0.id == event.transfer }!
    precondition(card.binding == event.fileBinding && card.state == event.fileState)
    if event.direction == 1 { precondition(card.outgoing);sawOutgoing=true }
    else {
      precondition(!card.outgoing)
      if event.fileState == 2 { savedID=event.transfer;nativeBinding=event.fileBinding;sawPending=true }
      if event.fileState == 3 { precondition(event.transfer == savedID && event.fileBinding == nativeBinding);sawProgress=true }
      if event.fileState == 5 { precondition(event.transfer == savedID && event.fileBinding == nativeBinding && event.completed == 17);sawSaved=true }
    }
  }
  precondition(sawPending && sawProgress && sawSaved && sawOutgoing && !model.fileSupported)
  print("PASS real CoreFileLane/Facade JSON -> Swift decoder/model incoming0 pending/progress/saved and outgoing1")
  print("PASS original metadata exact64/UTF8/bounds/native generation and card peer/binding isolation; synthetic only")

  // Test-only enable/Offer; actual production bound Cancel goes through public C API.
  model.files.removeAll()
  let source=URL(fileURLWithPath:keyPath).deletingLastPathComponent().appendingPathComponent("bound-source.bin")
  try! Data("bound-cancel-test".utf8).write(to:source)
  let fileID=client.testOfferFile(source.path);precondition(fileID != 0)
  spin { model.files.contains { $0.id == fileID && $0.state == 1 } }
  let actualCard=model.files.first { $0.id == fileID }!, actualBinding=actualCard.binding!
  let invalidBindings=[FileBinding(generation:actualBinding.generation+1,nativeGeneration:actualBinding.nativeGeneration,peer:actualBinding.peer,transfer:fileID),
                       FileBinding(generation:actualBinding.generation,nativeGeneration:actualBinding.nativeGeneration+1,peer:actualBinding.peer,transfer:fileID),
                       FileBinding(generation:actualBinding.generation,nativeGeneration:actualBinding.nativeGeneration,peer:String(repeating:"c",count:68),transfer:fileID),
                       FileBinding(generation:actualBinding.generation,nativeGeneration:actualBinding.nativeGeneration,peer:actualBinding.peer,transfer:fileID+1)]
  for wrong in invalidBindings {
    var completed=false
    client.file(3,binding:wrong,path:nil){id,code in precondition(id == 0 && code != 0);completed=true}
    spin { completed };precondition(model.files.first { $0.id == fileID }?.state == 1)
  }
  model.fileAction(3,card:actualCard)
  spin { model.files.first { $0.id == fileID }?.state == 6 }
  var rejectedTerminal=false
  client.file(3,binding:actualBinding,path:nil){id,code in precondition(id == 0 && code != 0);rejectedTerminal=true}
  spin { rejectedTerminal }
  print("PASS actual native offer event -> adapter cache -> bound public Cancel -> state6; stale UI/native/peer/ID and terminal rejection")
  let selectedSource=FileSourceBinding(generation:actualBinding.generation,nativeGeneration:actualBinding.nativeGeneration,peer:actualBinding.peer)
  for invalid in [FileSourceBinding(generation:selectedSource.generation+1,nativeGeneration:selectedSource.nativeGeneration,peer:selectedSource.peer),
                  FileSourceBinding(generation:selectedSource.generation,nativeGeneration:selectedSource.nativeGeneration+1,peer:selectedSource.peer),
                  FileSourceBinding(generation:selectedSource.generation,nativeGeneration:selectedSource.nativeGeneration,peer:String(repeating:"c",count:68))] {
    var rejected=false
    client.offerFile(source.path,binding:invalid){id,code in precondition(id == 0 && code != 0);rejected=true}
    spin { rejected }
    rejected=false
    client.offerImage(source.path,binding:invalid){id,code in precondition(id == 0 && code != 0);rejected=true}
    spin { rejected }
  }
  // Native metadata routing only: this is not an image decode/byte-transfer
  // acceptance. Real image formats and peer receive/send are E follow-up.
  let imageRoute=source.deletingLastPathComponent().appendingPathComponent("image-route.png")
  try! Data("image route fixture".utf8).write(to:imageRoute)
  var imageID:UInt64=0
  client.offerImage(imageRoute.path,binding:selectedSource){id,code in precondition(code == 0 && id != 0);imageID=id}
  spin { imageID != 0 && model.files.contains { $0.id == imageID && $0.state == 1 } }
  let imageCard=model.files.first { $0.id == imageID }!;precondition(imageCard.image && !imageCard.directory)
  model.fileAction(3,card:imageCard);spin { model.files.first { $0.id == imageID }?.state == 6 }
  print("PASS native image source operation5 attribute routing/Cancel and stale source rejection; metadata-only fixture")
  // Synthetic local readiness notification; remote capability negotiation remains off.
  model.apply(SessionEvent(fileSourceBinding:selectedSource,generation:model.generation,kind:13))
  let captured=model.captureFileSource()!
  precondition(model.canOfferFile && model.canOfferImage && !model.fileSubmitting)
  model.sendImage(source)
  spin { !model.fileSubmitting }
  precondition(model.previews.isEmpty,"Non-image content must fail preview before offering")

  model.offerSelectedFile(source.path,source:captured)
  spin { model.files.contains { $0.generation == model.generation && $0.id != fileID && $0.state == 1 } }
  let selectedCard=model.files.first { $0.generation == model.generation && $0.id != fileID && $0.state == 1 }!
  model.fileAction(3,card:selectedCard)
  spin { model.files.first { $0.id == selectedCard.id && $0.generation == model.generation }?.state == 6 }
  print("PASS immutable source selection -> production Offer -> native allocated ID/event -> Cancel; wrong UI/native/peer rejected")
  let fileRoot=source.deletingLastPathComponent()
  for encoding in ["base64","hex"] {
    for mode in ["60","62"] {
      for size in [0,900] {
        let name="request-\(encoding)-\(mode)-\(size).json", url=fileRoot.appendingPathComponent("request-\(encoding)-\(mode)-\(size).json")
        try! Data((0..<size).map { UInt8($0 % 256) }).write(to:url)
        model.offerSelectedFile(url.path,source:captured)
        spin { model.files.contains { $0.generation == model.generation && $0.name == name && $0.state == 4 } }
        precondition(model.files.first { $0.generation == model.generation && $0.name == name }?.completed == UInt64(size))
      }
    }
  }
  print("PASS live original adapter outgoing authenticated base64/hex x GETFILEDATA/GETDIRFILES x zero/900 JSON fixtures")

  func signal(_ name:String) { try! Data().write(to:fileRoot.appendingPathComponent(name)) }
  func waitFileOffer(_ name:String) -> FileCard {
    spin { model.files.contains { $0.generation == model.generation && $0.name == name && $0.state == 2 } }
    return model.files.first { $0.generation == model.generation && $0.name == name && $0.state == 2 }!
  }
  signal("ready-incoming")
  let rejection=waitFileOffer("core-reject.bin")
  model.fileAction(4,card:rejection)
  spin { model.files.first { $0.id == rejection.id && $0.generation == model.generation }?.state == 8 }
  signal("rejected-incoming")
  let incomingSave=waitFileOffer("core-save.bin"), destination=fileRoot.appendingPathComponent("online-saved.bin")
  precondition(!FileManager.default.fileExists(atPath:destination.path))
  signal("save-authorized")
  model.fileAction(2,card:incomingSave,path:destination.path)
  spin { model.files.first { $0.id == incomingSave.id && $0.generation == model.generation }?.state == 5 }
  precondition(try! Data(contentsOf:destination) == Data("online-save-data!".utf8))
  signal("saved-incoming")
  let noOverwrite=waitFileOffer("core-existing.bin")
  model.fileAction(2,card:noOverwrite,path:destination.path)
  spin { model.files.first { $0.id == noOverwrite.id && $0.generation == model.generation }?.state == 7 }
  precondition(model.files.first { $0.id == noOverwrite.id && $0.generation == model.generation }?.failure == 4)
  precondition(try! Data(contentsOf:destination) == Data("online-save-data!".utf8))
  precondition(try! FileManager.default.contentsOfDirectory(atPath:fileRoot.path).allSatisfy { !$0.hasSuffix(".part") })
  print("PASS independent Python signed offers -> live adapter pending/Reject8/Save5 exact17 bytes/no-overwrite7-error4")
  signal("existing-finished")
  let old = model.generation; model.disconnect(); spin { !model.active }
  client.testAutomaticTrust(true)
  model.connect(); spin { model.ready }
  precondition(model.generation != old && model.trustOffer == nil)
  model.confirm(stale, accept: false); precondition(model.active)
  client.testAutomaticTrust(false)
  print("PASS cached same-key reconnect automatic, stale manual answer ignored")
  model.draft = "Swift 重连 👋\n第二轮"; model.send()
  spin { model.messages.filter { $0.outgoing && $0.delivery == "送达" }.count == 2 }
  spin { model.messages.contains { !$0.outgoing && $0.text == "独立对端 👋\n第二轮" } }
  precondition(client.testEnableFiles())
  var staleSourceRejected=false
  client.offerFile(source.path,binding:captured){id,code in precondition(id == 0 && code != 0);staleSourceRejected=true}
  spin { staleSourceRejected }
  signal("ready-reconnected")
  let reconnected=waitFileOffer("core-reconnect.bin"), reconnectedDestination=fileRoot.appendingPathComponent("reconnected-saved.bin")
  precondition(reconnected.binding?.generation != incomingSave.binding?.generation)
  let cardCount=model.files.count
  model.fileAction(2,card:incomingSave,path:reconnectedDestination.path)
  precondition(model.files.count == cardCount && !FileManager.default.fileExists(atPath:reconnectedDestination.path))
  var oldSaveRejected=false
  client.file(2,binding:incomingSave.binding!,path:reconnectedDestination.path){id,code in precondition(id == 0 && code != 0);oldSaveRejected=true}
  spin { oldSaveRejected }
  signal("reconnect-authorized")
  model.fileAction(2,card:reconnected,path:reconnectedDestination.path)
  spin { model.files.first { $0.id == reconnected.id && $0.generation == model.generation }?.state == 5 }
  precondition(try! Data(contentsOf:reconnectedDestination) == Data("online-save-data!".utf8))
  precondition(!model.fileSupported)
  print("PASS Stop/reconnect/reconfirm/new file context and independent TCP Save; old displayed card/native action rejected")
  // Fresh handle has no experimental raw lane; drive production automatic Prepare.
  model.disconnect();spin { !model.active };model.connect();spin { model.trustOffer != nil }
  model.confirm(model.trustOffer!,accept:true);spin { model.ready }
  signal("checked-start");spin { FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("checked-conflict").path) }
  spin { client.testFilePrepareError()==7 }
  precondition(client.testCheckedContext()==0 && model.ready && !model.fileSupported)
  model.draft="conflict text receipt";model.send()
  spin { model.messages.contains { $0.outgoing && $0.text=="conflict text receipt" && $0.delivery=="送达" } }
  precondition(client.testFilePrepareError()==7 && !model.fileSupported)
  signal("checked-release");spin { model.canOfferFile }
  let strictSource=model.captureFileSource()!;precondition(strictSource.context != 0 && model.canOfferImage)
  model.offerSelectedFile(source.path,source:strictSource)
  spin { model.files.contains { $0.binding?.context == strictSource.context && $0.state == 1 } }
  let strictCard=model.files.last!
  model.fileAction(3,card:strictCard);spin { model.files.last?.state==6 }
  signal("checked-incoming");let checkedReject=waitFileOffer("checked-reject.bin")
  precondition(checkedReject.binding?.context==strictSource.context)
  model.fileAction(4,card:checkedReject);spin { model.files.last?.state==8 }
  signal("checked-rejected");let checkedSave=waitFileOffer("checked-save.bin")
  precondition(checkedSave.binding?.context==strictSource.context)
  client.testPauseCompletions(true)
  model.fileAction(2,card:checkedSave,path:String(repeating:"x",count:4097))
  spin { client.testPendingCompletions()==1 }
  let checkedDestination=fileRoot.appendingPathComponent("checked-saved.bin")
  signal("checked-save-authorized");model.fileAction(2,card:checkedSave,path:checkedDestination.path)
  spin { if let c=model.files.last, c.directory { precondition(c.total==65575) };return model.files.last?.state==5 }
  precondition(try! Data(contentsOf:checkedDestination)==Data("online-save-data!".utf8))
  // Stop only adapter draining. Native directory/pump continue receiving and
  // queue a real old-context event; inspect its head without consuming it.
  client.testPauseDrain(true);signal("checked-saved")
  var queuedDeadline=Date().addingTimeInterval(5)
  while client.testQueuedFileContext("checked-queued.bin") != strictSource.context && Date()<queuedDeadline { usleep(1000) }
  precondition(client.testQueuedFileContext("checked-queued.bin")==strictSource.context)
  signal("checked-revoke")
  // Hold main queue delivery while io observes native revocation.
  let deadline=Date().addingTimeInterval(5)
  while client.testCheckedContext() != 0 && Date()<deadline { usleep(1000) }
  precondition(client.testCheckedContext()==0)
  var staleAction=false
  client.file(3,binding:strictCard.binding!,path:nil){id,code in precondition(id==0 && code != 0);staleAction=true}
  spin { !model.fileSupported }
  precondition(model.files.isEmpty && model.ready)
  signal("checked-restore")
  queuedDeadline=Date().addingTimeInterval(5)
  while client.testCheckedContext()==0 && Date()<queuedDeadline { usleep(1000) }
  precondition(client.testCheckedContext() != 0)
  client.testPauseDrain(false);spin { model.canOfferFile }
  precondition(model.files.isEmpty,"Old Facade file_event must be dropped after new context")
  let restored=model.captureFileSource()!;precondition(restored.context != strictSource.context && restored.nativeGeneration==strictSource.nativeGeneration)
  model.offerSelectedFile(source.path,source:strictSource);precondition(!model.fileSubmitting)
  var staleOffer=false
  client.offerFile(source.path,binding:strictSource){id,code in precondition(id==0 && code != 0);staleOffer=true}
  model.fileAction(2,card:strictCard,path:fileRoot.appendingPathComponent("stale-panel.bin").path)
  client.testPauseDrain(true)
  model.offerSelectedFile(source.path,source:restored)
  spin { client.testPendingCompletions()==5 }
  precondition(model.fileSubmitting)
  client.testPauseCompletions(false)
  var deliveredOldCompletions=false;DispatchQueue.main.async { deliveredOldCompletions=true }
  spin { deliveredOldCompletions && staleOffer && staleAction }
  precondition(model.fileSubmitting && model.error==nil,"Late failed old-context callback cannot reset new submission")
  client.testPauseDrain(false)
  spin { model.files.contains { $0.binding?.context == restored.context && $0.state == 1 } }
  let fresh=model.files.last!;model.fileAction(3,card:fresh)
  spin { model.files.last?.state == 6 }
  precondition(!FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("stale-panel.bin").path))
  signal("checked-reused");let reused=waitFileOffer("checked-reuse.bin")
  precondition(reused.id==checkedReject.id && reused.binding?.context==restored.context && reused.binding != checkedReject.binding)
  let reuseDestination=fileRoot.appendingPathComponent("checked-reuse-saved.bin")
  model.fileAction(2,card:checkedReject,path:reuseDestination.path)
  var oldReuseRejected=false
  client.file(2,binding:checkedReject.binding!,path:reuseDestination.path){id,code in precondition(id==0 && code != 0);oldReuseRejected=true};spin { oldReuseRejected }
  precondition(!FileManager.default.fileExists(atPath:reuseDestination.path))
  signal("checked-reuse-authorized");model.fileAction(2,card:reused,path:reuseDestination.path)
  spin { if let c=model.files.last, c.directory { precondition(c.total==65575) };return model.files.last?.state==5 }
  precondition(try! Data(contentsOf:reuseDestination)==Data("online-save-data!".utf8))
  print("PASS live checked Reject/Save exact bytes, original queued event dropped after context replacement, reused incoming ID with old panel/direct Save rejected, late failed completion isolated, conflict text delivered")
  print("PASS production automatic checked Ready: real TCP conflict/recovery, EC65920006, native revocation while main held, stale direct command/source/panel refusal, new context Offer/Cancel")
  signal("directory-start")
  let directory=waitFileOffer("目录 资料 👋"), folderTarget=fileRoot.appendingPathComponent("saved-directory")
  precondition(directory.directory && directory.total==65575 && directory.binding?.context==restored.context)
  signal("directory-authorized-0");model.fileAction(2,card:directory,path:folderTarget.path)
  spin { if let c=model.files.last, c.directory { precondition(c.total==65575) };return model.files.last?.state==5 }
  precondition(try! Data(contentsOf:folderTarget.appendingPathComponent("嵌套/中文 文件.bin"))==Data("directory fixture".utf8))
  precondition(FileManager.default.fileExists(atPath:folderTarget.appendingPathComponent("嵌套/empty").path))
  precondition(try! Data(contentsOf:folderTarget.appendingPathComponent("嵌套/chunks.bin"))==Data((0..<65553).map {UInt8(($0*37+11)&255)}))
  precondition(try! Data(contentsOf:folderTarget.appendingPathComponent("表情 👋.txt"))==Data("emoji".utf8))
  precondition(model.files.last?.completed==65575 && model.files.last?.total==65575)
  spin { FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("directory-closed-0").path) }
  signal("directory-saved");let broken=waitFileOffer("目录 资料 👋"), brokenTarget=fileRoot.appendingPathComponent("truncated-directory")
  signal("directory-authorized-1");model.fileAction(2,card:broken,path:brokenTarget.path)
  spin { model.files.last?.state==7 };precondition(!FileManager.default.fileExists(atPath:brokenTarget.path))
  signal("directory-truncated");let cancelledFolder=waitFileOffer("目录 资料 👋"), cancelTarget=fileRoot.appendingPathComponent("cancelled-directory")
  signal("directory-authorized-2");model.fileAction(2,card:cancelledFolder,path:cancelTarget.path)
  spin { model.files.last?.state==3 && model.files.last!.completed>0 };model.fileAction(3,card:cancelledFolder)
  spin { model.files.last?.state==6 && FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("directory-closed-2").path) }
  precondition(!FileManager.default.fileExists(atPath:cancelTarget.path))
  signal("directory-cancelled");let revokedFolder=waitFileOffer("目录 资料 👋"), revokedTarget=fileRoot.appendingPathComponent("revoked-directory")
  signal("directory-authorized-3");model.fileAction(2,card:revokedFolder,path:revokedTarget.path)
  spin { model.files.last?.state==3 && model.files.last!.completed>0 }
  signal("directory-revoke");spin { !model.fileSupported && FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("directory-closed-3").path) }
  precondition(!FileManager.default.fileExists(atPath:revokedTarget.path))
  signal("directory-restore");spin { model.canOfferFile }
  signal("directory-recovered");let existingFolder=waitFileOffer("目录 资料 👋")
  model.fileAction(2,card:existingFolder,path:folderTarget.path);spin { model.files.last?.state==7 }
  precondition(try! Data(contentsOf:folderTarget.appendingPathComponent("嵌套/中文 文件.bin"))==Data("directory fixture".utf8))
  precondition(try! FileManager.default.contentsOfDirectory(atPath:fileRoot.path).allSatisfy { !$0.hasPrefix(".LanTrans-dir-") })
  print("PASS live checked encrypted directory receive: actual Windows SendDirFile stream exact bytes, fixed known offer total, >5000 entries, early EOF/cancel/context withdrawal cleanup, recovered no-overwrite target")
  precondition(model.canOfferDirectory && model.canOfferImage)
  for encoding in ["base64","hex"] {
    let name="outgoing-\(encoding)-folder", root=fileRoot.appendingPathComponent(name)
    try! FileManager.default.createDirectory(at:root.appendingPathComponent("嵌套/empty"),withIntermediateDirectories:true)
    try! Data("directory fixture".utf8).write(to:root.appendingPathComponent("嵌套/中文17.bin"))
    for i in 0..<5000 { try! Data("data".utf8).write(to:root.appendingPathComponent("large-\(i)")) }
    try! Data().write(to:root.appendingPathComponent("zero.bin"))
    try! Data((0..<65537).map {UInt8($0%256)}).write(to:root.appendingPathComponent("multi.bin"))
    model.offerSelectedFile(root.path,source:model.captureFileSource()!)
    // Thousands of original formatter/body queue turns and filesystem writes
    // exceed the small-message deadline on hosted runners. Keep exact totals,
    // terminal failure and byte assertions; only this large operation gets 90s.
    spin({
      if let c=model.files.first(where:{$0.name==name}) {
        precondition(c.total==85554,"large directory \(name) total=\(c.total)")
        precondition(c.state != 7 && c.state != 6 && c.state != 8,"large directory \(name) state=\(c.state) error=\(c.failure) done=\(c.completed)/\(c.total)")
      }
      return model.files.contains {$0.name==name && $0.state==4}
    },seconds:90)
    let sent=model.files.first {$0.name==name}!;precondition(sent.directory && sent.completed==85554 && sent.total==85554)
  }
  let cancelRoot=fileRoot.appendingPathComponent("outgoing-cancel-folder")
  try! FileManager.default.createDirectory(at:cancelRoot,withIntermediateDirectories:true)
  try! Data(repeating:0x61,count:32*1024*1024).write(to:cancelRoot.appendingPathComponent("large.bin"))
  model.offerSelectedFile(cancelRoot.path,source:model.captureFileSource()!)
  spin { FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("directory-send-started").path) && model.files.last?.state==3 }
  let cancelling=model.files.last!;signal("directory-send-cancel");model.fileAction(3,card:cancelling)
  spin { model.files.last?.state==6 }
  print("PASS checked original directory sender: source-bound folder selection, real traversal/formatter, base64/hex continuous encrypted multichunk trees, active cancellation/join")
  let slowRoot=fileRoot.appendingPathComponent("outgoing-slow-folder")
  try! FileManager.default.createDirectory(at:slowRoot,withIntermediateDirectories:true)
  try! Data(repeating:0x62,count:128*1024*1024).write(to:slowRoot.appendingPathComponent("large.bin"))
  model.offerSelectedFile(slowRoot.path,source:model.captureFileSource()!)
  spin({
    if let card=model.files.first(where:{$0.name=="outgoing-slow-folder"}) {precondition(card.state != 7,"live slow drain falsely timed out")}
    return model.files.contains {$0.name=="outgoing-slow-folder" && $0.state==4} && FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("directory-slow-complete").path)
  },seconds:70)
  var slowReport:String?;client.report {slowReport=$0};spin {slowReport != nil}
  let slowCard=model.files.first {$0.name=="outgoing-slow-folder"}!
  let slowRows=slowReport!.split(separator:"\n").compactMap {line -> [String:String]? in
   guard let data=String(line).data(using:.utf8),let row=try? JSONSerialization.jsonObject(with:data) as? [String:String],row["category"]=="104",row["transfer"]==String(slowCard.id) else{return nil};return row
  }
  precondition(slowRows.contains {row in
    let idle=UInt64(row["send_idle_max_ms"] ?? "") ?? 0
    let updates=UInt64(row["drain_updates"] ?? "") ?? 0
    return idle>=10000 && updates>0
  },"slow case must actually exceed the former send-idle deadline and observe drain progress")
  print("SLOW RECOVERY",slowRows)
  print("PASS production runner: slow receiver for 16 seconds remains live then exact encrypted directory recovery")
  // Exercise the production idle deadline with a live peer that stops reading.
  let stallRoot=fileRoot.appendingPathComponent("outgoing-stall-folder")
  try! FileManager.default.createDirectory(at:stallRoot,withIntermediateDirectories:true)
  try! Data(repeating:0x62,count:128*1024*1024).write(to:stallRoot.appendingPathComponent("large.bin"))
  model.offerSelectedFile(stallRoot.path,source:model.captureFileSource()!)
  spin({ model.files.contains {$0.name=="outgoing-stall-folder" && $0.state==7} },seconds:30)
  signal("directory-stall-timeout")
  spin { FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("directory-stall-closed").path) }
  let stalled=model.files.first {$0.name=="outgoing-stall-folder"}!
  precondition(stalled.failure==5 && stalled.completed<stalled.total)
  var stallReport:String?;client.report {stallReport=$0};spin {stallReport != nil}
  let snapshots=stallReport!.split(separator:"\n").compactMap {line -> [String:String]? in
    guard let data=String(line).data(using:.utf8),let row=try? JSONSerialization.jsonObject(with:data) as? [String:String],row["category"]=="203",row["transfer"]==String(stalled.id) else {return nil};return row
  }
  precondition(snapshots.contains {row in
    let idle=UInt64(row["idle_ms"] ?? "") ?? 0
    let pending=UInt64(row["pending_bytes"] ?? "") ?? 0
    let socketBlocked=row["socket_writable"]=="0" && row["io_flags"]=="5"
        let calls=UInt64(row["send_calls"] ?? "") ?? 0
    let positive=UInt64(row["send_positive"] ?? "") ?? 0
    let writable=UInt64(row["select_writable"] ?? "") ?? 0
    let blocked=UInt64(row["select_unwritable"] ?? "") ?? 0
    let queued=UInt64(row["pending_max"] ?? "") ?? 0
    return idle>=10000 && pending>0 && socketBlocked && row["producer_status"]=="0" && calls>=positive && positive>0 && writable>0 && blocked>0 && queued>=pending && row["tcp_info_known"]=="1"
  }, "Backpressure timeout snapshot must survive native bridge and numeric journal export")
  print("STALL SNAPSHOT", snapshots)
  print("PASS deliberate receiver backpressure: pending ciphertext, unwritable socket and idle deadline persist before failure; no total-duration timeout")
  // Real ImageIO-generated formats: explicit Save, exact plaintext, then bounded preview.
  signal("image-phase")
  for encoding in ["base64","hex"] {
    for ext in ["png","jpg","gif","bmp"] {
      let name="image-out-\(encoding).\(ext)", target=fileRoot.appendingPathComponent("image-out-\(encoding).\(ext)")
      try! FileManager.default.copyItem(at:fileRoot.appendingPathComponent("images/source.\(ext)"),to:target)
      precondition(model.canOfferImage,"image admission must be ready")
      model.sendImage(target)
      spin { model.error != nil || model.files.contains {$0.name==name && ($0.state==4 || $0.state==7)} }
      precondition(model.error == nil,"image UI error: \(model.error ?? "none") submitting=\(model.fileSubmitting)")
      let observed=model.files.first {$0.name==name}!
      precondition(observed.state==4,"image send failed state=\(observed.state) error=\(observed.failure) name=\(name)")
      let outgoing=model.files.first {$0.name==name}!
      spin {model.previews[outgoing.previewKey] != nil}
      precondition(model.files.first {$0.name==name}!.image)
    }
  }
  signal("image-start")
  for (index,ext) in ["png","jpg","gif","bmp"].enumerated() {
    let card=waitFileOffer("incoming.\(ext)");precondition(card.image && !card.directory)
    precondition(model.previews[card.previewKey]==nil)
    let target=fileRoot.appendingPathComponent("saved-image.\(ext)")
    signal("image-authorized-\(index)");model.fileAction(2,card:card,path:target.path)
    spin { model.files.first {$0.id==card.id}?.state==5 && model.previews[card.previewKey] != nil }
    precondition(try! Data(contentsOf:target)==Data(contentsOf:fileRoot.appendingPathComponent("images/source.\(ext)")))
    signal("image-saved-\(index)")
  }
  let corrupt=waitFileOffer("corrupt.png"), corruptTarget=fileRoot.appendingPathComponent("saved-corrupt.png")
  signal("image-authorized-4");model.fileAction(2,card:corrupt,path:corruptTarget.path)
  spin { model.files.first {$0.id==corrupt.id}?.state==5 && model.previewNotes[corrupt.previewKey] != nil }
  precondition(model.previews[corrupt.previewKey]==nil && (try! Data(contentsOf:corruptTarget))==Data("not a PNG image".utf8))
  signal("image-corrupt-saved")
  for (index,name) in [(5,"truncated.png"),(6,"cancelled.png"),(7,"revoked.png")] {
    let card=waitFileOffer(name), target=fileRoot.appendingPathComponent("saved-\(name)")
    signal("image-authorized-\(index)");model.fileAction(2,card:card,path:target.path)
    if index==5 {
      let end=Date().addingTimeInterval(12)
      while model.files.first(where:{$0.id==card.id})?.state != 7 && Date()<end {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
      precondition(model.files.first(where:{$0.id==card.id})?.state==7,"truncated cards=\(model.files.map {"\($0.name):\($0.state):\($0.completed)/\($0.total)"}) supported=\(model.fileSupported)")
      signal("image-truncated")
    }
    else {
      spin {model.files.last?.state==3 && model.files.last!.completed>0}
      if index==6 {model.fileAction(3,card:card);spin {model.files.last?.state==6};signal("image-cancelled")}
      else {signal("image-revoke");spin {!model.fileSupported}}
      spin {FileManager.default.fileExists(atPath:fileRoot.appendingPathComponent("image-closed-\(index)").path)}
    }
    precondition(!FileManager.default.fileExists(atPath:target.path) && model.previews[card.previewKey]==nil)
  }
  precondition(try! FileManager.default.contentsOfDirectory(atPath:fileRoot.path).allSatisfy {!$0.hasPrefix(".LanTrans-")})
  signal("image-restore");spin {model.canOfferImage}
  // Real UI path must reject bad sources before posting any image offer.
  let emptyImage=fileRoot.appendingPathComponent("empty-image.png")
  try! Data().write(to:emptyImage)
  let overImage=fileRoot.appendingPathComponent("over-image.png")
  _ = FileManager.default.createFile(atPath:overImage.path,contents:nil)
  let overHandle=try! FileHandle(forWritingTo:overImage);try! overHandle.truncate(atOffset:50*1024*1024+1);try! overHandle.close()
  for bad in [emptyImage,overImage,corruptTarget] {
    let count=model.files.count;model.sendImage(bad);spin {!model.fileSubmitting}
    precondition(model.files.count==count && model.error != nil)
  }
  print("PASS checked real PNG/JPEG/GIF/BMP encrypted receive exact bytes/explicit Save/bounded preview and base64+hex sender bytes/replay refusal")
  var diagnosticReport:String?=nil;client.report {diagnosticReport=$0};spin {diagnosticReport != nil}
  precondition(diagnosticReport!.contains("file_request_authorized=") && diagnosticReport!.contains("file_request_rejected=") && diagnosticReport!.contains("file_body_started="))
  for reason in ["file_request_outer_rejected=", "file_request_encoding_rejected=", "file_request_signature_rejected="] {
   precondition(diagnosticReport!.contains(reason), "missing classified real request rejection: " + reason)
  }
  precondition(diagnosticReport!.contains("file_request_outer_rejected=") && diagnosticReport!.contains("\"side\":\"mac\"") && diagnosticReport!.contains("运行文件SHA256"))
  precondition(!diagnosticReport!.contains("image-out-") && !diagnosticReport!.contains(fileRoot.path))
  model.draft = "timeout draft"; model.send()
  spin { model.messages.contains { $0.outgoing && $0.delivery == "超时未送达" } }
  precondition(model.draft == "timeout draft")
  precondition(model.messages.filter { !$0.outgoing }.count == 2)
  model.disconnect(); spin { !model.active }; precondition(model.discoveredContacts.isEmpty)
  model.connect(); spin { model.trustOffer != nil }; model.confirm(model.trustOffer!, accept: false)
  spin { !model.active }; precondition(!model.ready)
  model.shutdown()
  print("PASS actual Swift original-core model: automatic first-key cache and pinned reconnect, UTF8/retry/receipt, duplicate receive, stale trust isolation, timeout draft recovery and presence cleanup")
 }
}
