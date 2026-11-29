import Foundation
final class FakeClient: SessionClient {
 var onEvent: ((SessionEvent) -> Void)?
 let reportURL = URL(fileURLWithPath: "/synthetic-report")
 var completion: ((UInt64, Int32) -> Void)?
 var disconnected: [UInt64] = [], trusted: [UInt64] = []
 var sendResult: Int32 = 0
 var fileCalls: [UInt32] = []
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
 }
}
