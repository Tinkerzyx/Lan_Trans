import Foundation

private final class HistoryClient: SessionClient {
    var supportsBackgroundReceive: Bool {true}
    var supportsDiscovery: Bool {true}
    var onEvent: ((SessionEvent)->Void)?
    let reportURL=URL(fileURLWithPath:"/unused-history-test-report")
    var networkCalls=0
    func browse(completion:@escaping(UInt64,Int32)->Void) {completion(11,0)}
    func connect(_ ip:String,completion:@escaping(UInt64,Int32)->Void) {networkCalls+=1;completion(11,0)}
    func connectContact(_ contact:PresenceContact,completion:@escaping(UInt64,Int32)->Void) {networkCalls+=1;completion(11,0)}
    func disconnect(_ generation:UInt64) {}
    func trust(_ generation:UInt64,accept:Bool) {networkCalls+=1}
    func send(_ text:String,generation:UInt64,completion:@escaping(UInt64,Int32)->Void) {networkCalls+=1;completion(0,5)}
    func report(_ completion:@escaping(String)->Void) {completion("unused")}
    func close() {}
}
@main struct HistoryProcessTests {
    @MainActor static func main() throws {
        let args=CommandLine.arguments
        let url=URL(fileURLWithPath:args[2])
        let client=HistoryClient()
        let model=ChatModel(client:client,historyURL:url)
        let id="LT3-"+String(repeating:"a",count:64)
        if args[1]=="write" {
            model.startDiscovery()
            let peer=PresenceContact(id:id,name:"Restart fixture",online:true,away:false,address:"127.0.0.1")
            model.apply(SessionEvent(contacts:[peer],generation:11,kind:12))
            model.inbox.apply(SessionEvent(generation:11,kind:22,text:"Persistent process fixture 👋",peerID:id,name:peer.name))
            model.inbox.apply(SessionEvent(fileBinding:FileBinding(generation:11,nativeGeneration:11,peer:id,transfer:9,context:91),generation:11,kind:21,text:"unfinished.bin",peerID:id,transfer:9,total:100,completed:10,fileState:3))
            model.flushHistory();model.shutdown()
            precondition(model.historyError==nil)
            print("PASS history writer process saved synthetic messages without key material")
        } else {
            precondition(client.networkCalls==0 && model.generation==0 && !model.active && model.historyError==nil)
            let peer=model.discoveredContacts.first {$0.id==id}!
            precondition(!peer.online)
            model.selectContact(peer)
            precondition(model.displayedMessages.first?.text=="Persistent process fixture 👋" && client.networkCalls==0)
            let card=model.inbox.attachments.first!.card
            precondition(card.state==7 && card.binding==nil && card.generation==0 && !model.canSend && !model.canOfferFile)
            model.flushHistory();model.shutdown()
            print("PASS separate reader process restored offline history, interrupted transfer, no network/trust calls or live authority")
        }
    }
}
