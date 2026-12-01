import Foundation
@main struct OriginalCoreIntegration {
 @MainActor static func spin(_ condition: () -> Bool, seconds: TimeInterval = 15) {
  let end = Date().addingTimeInterval(seconds)
  while !condition() && Date() < end { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
  precondition(condition(), "original-core model integration timeout")
 }
 @MainActor static func main() {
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
  model.connect();spin {model.trustOffer != nil};let stale=model.trustOffer!
  precondition(!model.ready); model.confirm(stale, accept: true); spin { model.ready }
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
  let decoded=decode(metadata)!
  precondition(decoded.transfer == UInt64.max && decoded.total == 9007199254740993 && decoded.text == "中文 👋.bin")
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

  let old = model.generation; model.disconnect(); spin { !model.active }
  model.connect(); spin { model.trustOffer != nil }
  precondition(model.generation != old && !model.ready)
  model.confirm(stale, accept: false); precondition(model.active)
  model.confirm(model.trustOffer!, accept: true); spin { model.ready }
  model.draft = "Swift 重连 👋\n第二轮"; model.send()
  spin { model.messages.filter { $0.outgoing && $0.delivery == "送达" }.count == 2 }
  spin { model.messages.contains { !$0.outgoing && $0.text == "独立对端 👋\n第二轮" } }
  model.draft = "timeout draft"; model.send()
  spin { model.messages.contains { $0.outgoing && $0.delivery == "超时未送达" } }
  precondition(model.draft == "timeout draft")
  precondition(model.messages.filter { !$0.outgoing }.count == 2)
  model.disconnect(); spin { !model.active }; precondition(model.discoveredContacts.isEmpty)
  model.connect(); spin { model.trustOffer != nil }; model.confirm(model.trustOffer!, accept: false)
  spin { !model.active }; precondition(!model.ready)
  model.shutdown()
  print("PASS actual Swift original-core model: explicit trust, UTF8/retry/receipt, duplicate receive, pinned reconnect requires consent, stale trust isolation, timeout draft recovery and presence cleanup")
 }
}
