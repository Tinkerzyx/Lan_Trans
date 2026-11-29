import Foundation
@main struct ModelIntegration {
 @MainActor static func spin(_ condition: () -> Bool, seconds: TimeInterval = 12) {
  let end=Date().addingTimeInterval(seconds)
  while !condition() && Date()<end { RunLoop.current.run(until:Date().addingTimeInterval(0.01)) }
  precondition(condition(),"model integration state timeout")
 }
 @MainActor static func main() {
  let client=SessionTransport(),model=ChatModel(client:client);model.ip="127.0.0.1"
  model.connect();spin({model.trustOffer != nil});let oldOffer=model.trustOffer!
  precondition(!model.ready);model.confirm(oldOffer,accept:true);spin({model.ready})
  model.draft="Swift 界面模型 👋\n第二行";model.send()
  spin({model.messages.contains{$0.outgoing&&$0.delivery=="送达"}})
  spin({model.messages.contains{!$0.outgoing&&$0.text=="独立对端 👋\n第一轮"}})
  let old=model.generation;model.disconnect();spin({!model.active});model.connect();spin({model.ready})
  precondition(model.generation != old && model.trustOffer == nil)
  model.confirm(oldOffer,accept:false)
  model.draft="Swift 重连 👋\n第二轮";model.send()
  spin({model.messages.filter{$0.outgoing&&$0.delivery=="送达"}.count==2})
  spin({model.messages.contains{!$0.outgoing&&$0.text=="独立对端 👋\n第二轮"}})
  model.disconnect();spin({!model.active});model.shutdown()
  print("PASS actual Swift transport/model -> C session handshake, explicit test trust, bidirectional UTF8/LF, retry/duplicate and reconnect with pinned key")
 }
}
