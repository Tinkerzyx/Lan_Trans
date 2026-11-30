import Foundation
@main struct OriginalCoreIntegration {
 @MainActor static func spin(_ condition: () -> Bool, seconds: TimeInterval = 15) {
  let end = Date().addingTimeInterval(seconds)
  while !condition() && Date() < end { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
  precondition(condition(), "original-core model integration timeout")
 }
 @MainActor static func main() {
  let model = ChatModel(client: SessionTransport()); model.ip = "127.0.0.1"
  model.connect(); spin { model.trustOffer != nil }; let stale = model.trustOffer!
  precondition(!model.ready); model.confirm(stale, accept: true); spin { model.ready }
  spin { model.discoveredContacts.contains { $0.online } }
  model.draft = "Swift 界面模型 👋\n第二行"; model.send()
  spin { model.messages.contains { $0.outgoing && $0.delivery == "送达" } }
  spin { model.messages.contains { !$0.outgoing && $0.text == "独立对端 👋\n第一轮" } }
  precondition(model.draft.isEmpty)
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
