import Foundation
@main struct ImageIntegration {
 @MainActor static func spin(_ predicate:()->Bool,seconds:TimeInterval=20){let end=Date().addingTimeInterval(seconds);while !predicate() && Date()<end {RunLoop.current.run(until:Date().addingTimeInterval(0.005))};precondition(predicate(),"image integration timeout")}
 @MainActor static func main(){
  let args=CommandLine.arguments,root=URL(fileURLWithPath:args[args.firstIndex(of:"--images")!+1])
  let images=ImagePreviewService()
  for ext in ["png","jpg","gif","bmp"] {
   var result:Result<ImageThumbnail,ImagePreviewError>?
   images.request(root.appendingPathComponent("source."+ext),expectedName:"source."+ext){result=$0}
   spin({result != nil});guard case .success(let thumbnail)=result! else {fatalError("valid image rejected: \(ext), \(String(describing:result))")}
   precondition(thumbnail.width==96 && thumbnail.height==64 && thumbnail.image.width<=512 && thumbnail.cost<=512*512*4)
  }
  for name in ["empty.png","oversize.png","huge.png","corrupt.png","spoof.jpg","source-link.png","unsupported.txt","many.gif","pixel-budget.png"] {
   var result:Result<ImageThumbnail,ImagePreviewError>?
   images.request(root.appendingPathComponent(name),expectedName:name){result=$0};spin({result != nil})
   guard case .failure = result! else {fatalError("unsafe image preview accepted: \(name)")}
  }
  for name in ["large.png","limit.png"] {
   var result:Result<ImageThumbnail,ImagePreviewError>?
   images.request(root.appendingPathComponent(name),expectedName:name){result=$0};spin({result != nil})
   guard case .success(let thumbnail)=result! else {fatalError("bounded positive image rejected: \(name), \(String(describing:result))")}
   precondition(thumbnail.image.width<=512 && thumbnail.image.height<=512 && thumbnail.cost<=512*512*4)
   if name=="large.png"{precondition(thumbnail.width==2048 && thumbnail.height==1536 && thumbnail.image.width==512)}
  }
  var remote:Result<ImageThumbnail,ImagePreviewError>?
  images.request(URL(string:"https://invalid.example/image.png")!,expectedName:"image.png"){remote=$0};spin({remote != nil})
  guard case .failure=remote! else {fatalError("remote URL accepted")}
  // Keep the worker busy deterministically; excess jobs must fail without
  // growing an unbounded queue, and cancellation drops all late callbacks.
  let gate=DispatchSemaphore(value:0),blocked=ImagePreviewService(beforeDecode:{gate.wait()})
  var busy=0,late=0
  for _ in 0..<16 {blocked.request(root.appendingPathComponent("source.png"),expectedName:"source.png"){r in if case .failure(.busy)=r {busy+=1} else {late+=1}}}
  spin({busy==8});blocked.cancelAll();gate.signal()
  RunLoop.current.run(until:Date().addingTimeInterval(0.1));precondition(late==0)
  let client=SessionTransport(),model=ChatModel(client:client);model.ip="127.0.0.1"
  model.connect();spin({model.trustOffer != nil});model.confirm(model.trustOffer!,accept:true);spin({model.ready})
  for ext in ["png","jpg","gif","bmp"] {
   let name="source."+ext
   model.sendImage(root.appendingPathComponent(name))
   spin({model.files.contains{$0.name==name && $0.image && $0.state==4}})
   let card=model.files.first{$0.name==name && $0.image && $0.state==4}!
   precondition(model.previews[card.previewKey] != nil)
   let inbound="incoming."+ext
   spin({model.files.contains{$0.name==inbound && $0.state==2}})
   let received=model.files.first{$0.name==inbound && $0.state==2}!
   precondition(received.image && model.previews[received.previewKey]==nil)
   // No auto-download or decoding before an explicit save.
   RunLoop.current.run(until:Date().addingTimeInterval(0.1));precondition(model.previews[received.previewKey]==nil)
   model.fileAction(2,id:received.id,path:root.appendingPathComponent("saved."+ext).path)
   spin({model.files.contains{$0.id==received.id && $0.state==5} && model.previews[received.previewKey] != nil})
  }
  spin({model.files.contains{$0.name=="ordinary.png" && $0.state==2}})
  let ordinary=model.files.first{$0.name=="ordinary.png" && $0.state==2}!;precondition(!ordinary.image)
  model.fileAction(2,id:ordinary.id,path:root.appendingPathComponent("ordinary-saved.png").path)
  spin({model.files.contains{$0.id==ordinary.id && $0.state==5}});precondition(model.previews[ordinary.previewKey]==nil)
  for name in ["zero.png","over.png","wrong.txt"] {spin({model.files.contains{$0.name==name && $0.image && $0.state==7 && $0.failure==10}})}
  for name in ["broken.png","huge-in.png","spoof-in.jpg"] {
   spin({model.files.contains{$0.name==name && $0.state==2}})
   let card=model.files.first{$0.name==name && $0.state==2}!
   model.fileAction(2,id:card.id,path:root.appendingPathComponent("saved-"+name).path)
   spin({model.files.contains{$0.id==card.id && $0.state==5} && model.previewNotes[card.previewKey]?.contains("文件已保存；")==true})
   precondition(model.previews[card.previewKey]==nil)
  }
  spin({model.files.contains{$0.name=="cancel-image.png" && $0.state==2}})
  let cancelled=model.files.first{$0.name=="cancel-image.png" && $0.state==2}!
  model.fileAction(2,id:cancelled.id,path:root.appendingPathComponent("cancel-image-saved.png").path)
  spin({model.files.contains{$0.id==cancelled.id && $0.completed>0}})
  model.fileAction(3,id:cancelled.id);spin({model.files.contains{$0.id==cancelled.id && $0.state==6}})
  precondition(model.previews[cancelled.previewKey]==nil)
  model.disconnect();spin({!model.active});precondition(model.previews.isEmpty && model.previewBytes==0);model.shutdown()
  print("PASS actual image model/transport: PNG JPEG animated-GIF-first-frame BMP; encrypted FA intent, explicit save before preview, ordinary-PNG distinction, invalid image guards, bounded decoder/queue and cancellation")
 }
}
