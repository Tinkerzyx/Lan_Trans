import Foundation
@main struct FileIntegration {
 @MainActor static func spin(_ condition: () -> Bool, seconds: TimeInterval = 45) {
  let end=Date().addingTimeInterval(seconds)
  while !condition() && Date()<end { RunLoop.current.run(until:Date().addingTimeInterval(0.003)) }
  precondition(condition(),"file model integration state timeout")
 }
 @MainActor static func main() {
  let args=ProcessInfo.processInfo.arguments,root=URL(fileURLWithPath:args[args.firstIndex(of:"--files")!+1])
  let client=SessionTransport(),model=ChatModel(client:client);model.ip="127.0.0.1"
  client.onEvent = { e in model.apply(e); if e.kind == 11 && e.fileState != 3 { print("FILE",e.transfer,e.fileState,e.text,e.exitCode); fflush(stdout) } }
  model.connect();spin({model.trustOffer != nil});model.confirm(model.trustOffer!,accept:true);spin({model.ready});precondition(model.canOfferFile)
  for index in 0..<20 {
   let source=root.appendingPathComponent("repeat-\(index).bin")
   model.fileAction(1,path:source.path)
   spin({model.files.contains{$0.outgoing && $0.name==source.lastPathComponent && $0.state==4}})
   spin({model.files.contains{$0.name=="repeat-in-\(index).bin" && $0.state==2}})
   let card=model.files.first{$0.name=="repeat-in-\(index).bin" && $0.state==2}!
   model.fileAction(2,id:card.id,path:root.appendingPathComponent("repeat-saved-\(index).bin").path)
   spin({model.files.contains{$0.id==card.id && $0.state==5}})
  }
  model.disconnect();spin({!model.active});model.connect();spin({model.ready})
  model.fileAction(1,path:root.appendingPathComponent("restart.bin").path)
  spin({model.files.contains{$0.name=="restart.bin" && $0.state==4}})
  for (index,size) in [0,17,65537,64*1024*1024].enumerated() {
   let source=root.appendingPathComponent("Mac 资料 👋 \(index).bin")
   model.fileAction(1,path:source.path)
   spin({model.files.contains{$0.outgoing && $0.name==source.lastPathComponent && $0.state==4}},seconds:90)
   precondition(model.files.last!.completed==UInt64(size))
   spin({model.files.last?.state==2})
   let incoming=model.files.last!;precondition(incoming.total==UInt64(size))
   model.fileAction(2,id:incoming.id,path:root.appendingPathComponent("saved-\(index).bin").path)
   spin({model.files.last?.state==5},seconds:90)
   precondition(model.files.last!.completed==UInt64(size))
  }
  model.fileAction(1,path:root.appendingPathComponent("ipdict.bin").path)
  spin({model.files.contains{$0.outgoing && $0.name=="ipdict.bin" && $0.state==4}})
  for name in ["source-link","source-directory","oversize.bin"] {
   model.fileAction(1,path:root.appendingPathComponent(name).path)
   spin({!model.fileSubmitting && model.files.last?.state==7})
  }
  model.fileAction(1,path:root.appendingPathComponent("changed.bin").path)
  spin({model.files.contains{$0.name=="changed.bin" && $0.state==7}})
  spin({model.files.contains{$0.name=="oversize-in.bin" && $0.state==7 && $0.failure==9 && $0.total==64*1024*1024*1024+1}})
  for name in ["existing","symlink","race","truncated","header-bad","cancel","timeout","reject","disconnect"] {
   spin({model.files.last?.state==2 && model.files.last?.name==name+".bin"})
   let card=model.files.last!
   if name=="reject" {model.fileAction(4,id:card.id);spin({model.files.contains{$0.id==card.id && $0.state==8}});continue}
   let destination=root.appendingPathComponent(name=="existing" ? "existing.bin" : name=="symlink" ? "dest-link" : name+"-saved.bin")
   model.fileAction(2,id:card.id,path:destination.path)
   if name=="cancel" {
    spin({model.files.contains{$0.id==card.id && $0.completed>0}})
    model.draft="文件期间文字 👋";model.send();spin({model.messages.last?.delivery=="送达"})
    model.fileAction(3,id:card.id);spin({model.files.contains{$0.id==card.id && $0.state==6}})
    model.fileAction(1,path:root.appendingPathComponent("after-cancel.bin").path)
    spin({model.files.contains{$0.name=="after-cancel.bin" && $0.state==4}})
   } else if name=="disconnect" {spin({model.files.last?.state==3});model.disconnect();spin({!model.active});precondition(model.files.last?.state==6)}
   else {spin({model.files.contains{$0.id==card.id && $0.state==7}},seconds:20)}
  }
  model.shutdown()
  print("PASS actual Swift file transport/model: bidirectional 0/17/65537/64MiB, source guards, no-overwrite, EOF/header/cancel/timeout/reject/disconnect and chat responsiveness")
 }
}
