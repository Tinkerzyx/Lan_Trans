import Foundation
import CoreGraphics
final class ImageFakeClient: SessionClient {
 var onEvent:((SessionEvent)->Void)?
 let reportURL=URL(fileURLWithPath:"/synthetic/report")
 var gen:UInt64=0,request:UInt64=0
 var operations:[UInt32]=[]
 var requiresBoundFileSource=false
 var imageBindings:[FileSourceBinding]=[]
 func offerImage(_ path:String,binding:FileSourceBinding,completion:@escaping(UInt64,Int32)->Void){imageBindings.append(binding);request+=1;completion(request,0)}
 func connect(_ ip:String,completion:@escaping(UInt64,Int32)->Void){gen+=1;completion(gen,0)}
 func disconnect(_ generation:UInt64){}
 func trust(_ generation:UInt64,accept:Bool){}
 func send(_ text:String,generation:UInt64,completion:@escaping(UInt64,Int32)->Void){completion(0,1)}
 func file(_ op:UInt32,transfer:UInt64,path:String?,generation:UInt64,completion:@escaping(UInt64,Int32)->Void){operations.append(op);if op==1 || op==5 {request+=1;completion(request,0)}else{completion(transfer,0)}}
 func report(_ completion:@escaping(String)->Void){completion("synthetic")}
 func close(){}
}
final class FakeImages: ImagePreviewClient {
 var jobs:[(Result<ImageThumbnail,ImagePreviewError>)->Void]=[]
 func request(_ url:URL,expectedName:String,completion:@escaping(Result<ImageThumbnail,ImagePreviewError>)->Void){jobs.append(completion)}
 func cancelAll(){} // Deliberately allows late completion to test the model guard.
 func finish(_ result:Result<ImageThumbnail,ImagePreviewError>){jobs.removeFirst()(result)}
}
@main struct ImageModelTests {
 @MainActor static func main(){
  let context=CGContext(data:nil,width:512,height:512,bitsPerComponent:8,bytesPerRow:512*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  let thumb=ImageThumbnail(image:context.makeImage()!,width:512,height:512)
  let client=ImageFakeClient(),images=FakeImages(),model=ChatModel(client:client,images:images)
  func ready(){model.ip="127.0.0.1";model.connect();model.apply(SessionEvent(generation:client.gen,kind:4,exitCode:1))}
  func disconnect(){let g=model.generation;model.disconnect();model.apply(SessionEvent(generation:g,kind:10))}
  ready();model.sendImage(URL(fileURLWithPath:"/synthetic/source.png"));precondition(model.fileSubmitting)
  disconnect();images.finish(.success(thumb));precondition(client.operations.isEmpty && model.previews.isEmpty)
  ready()
  model.apply(SessionEvent(generation:model.generation,kind:11,text:"in.png",transfer:900,total:17,fileState:2,attribute:0x01000001))
  precondition(images.jobs.isEmpty)
  model.fileAction(2,id:900,path:"/synthetic/in.png")
  model.apply(SessionEvent(generation:model.generation,kind:11,transfer:900,total:17,completed:17,fileState:5,attribute:0x01000001));precondition(images.jobs.count==1)
  disconnect();ready();images.finish(.success(thumb));precondition(model.previews.isEmpty)
  for index in 0..<24 {
   model.sendImage(URL(fileURLWithPath:"/synthetic/source.png"));images.finish(.success(thumb))
   model.apply(SessionEvent(generation:model.generation,kind:11,text:"image-\(index).png",transfer:client.request,total:17,completed:17,fileState:4,direction:1,attribute:0x01000001))
   if index==0 {model.expandedPreview=model.previews.values.first}
   precondition(model.previews.count<=16 && model.previewBytes<=16*1024*1024)
  }
  precondition(model.previews.count==16 && model.expandedPreview==nil)
  let count=client.operations.count
  model.sendImage(URL(fileURLWithPath:"/synthetic/empty.png"));images.finish(.failure(.size))
  precondition(!model.fileSubmitting && client.operations.count==count && model.error?.contains("50 MiB")==true)
  model.apply(SessionEvent(generation:model.generation,kind:11,text:"ordinary.png",transfer:1001,total:17,fileState:2,attribute:1))
  model.fileAction(2,id:1001,path:"/synthetic/ordinary.png");model.apply(SessionEvent(generation:model.generation,kind:11,transfer:1001,fileState:5,attribute:1));precondition(images.jobs.isEmpty)
  model.apply(SessionEvent(generation:model.generation,kind:11,text:"late.png",transfer:1002,total:17,fileState:2,attribute:0x01000001))
  model.fileAction(2,id:1002,path:"/synthetic/late.png");model.apply(SessionEvent(generation:model.generation,kind:11,transfer:1002,fileState:5,attribute:0x01000001));precondition(images.jobs.count==1)
  model.apply(SessionEvent(generation:model.generation,kind:11,transfer:1002,fileState:7,attribute:0x01000001));images.finish(.success(thumb));precondition(model.previews["\(model.generation)-1002"]==nil)
  model.sendImage(URL(fileURLWithPath:"/synthetic/source.png"));model.shutdown();images.finish(.success(thumb));precondition(model.previews.isEmpty && model.previewBytes==0)
  let bound=ImageFakeClient(), deferred=FakeImages();bound.requiresBoundFileSource=true
  let linked=ChatModel(client:bound,images:deferred);linked.ip="127.0.0.1";linked.connect()
  let peer="LT3-"+String(repeating:"b",count:64)
  linked.apply(SessionEvent(generation:bound.gen,kind:2,peerID:peer))
  linked.apply(SessionEvent(generation:bound.gen,kind:4,exitCode:1))
  let first=FileSourceBinding(generation:bound.gen,nativeGeneration:1,peer:peer,context:11)
  let second=FileSourceBinding(generation:bound.gen,nativeGeneration:1,peer:peer,context:12)
  linked.apply(SessionEvent(fileSourceBinding:first,generation:bound.gen,kind:13))
  let oldPanel=linked.captureImageSelection()!
  linked.apply(SessionEvent(fileSourceBinding:second,generation:bound.gen,kind:13))
  linked.sendImage(URL(fileURLWithPath:"/synthetic/source.png"),selection:oldPanel)
  precondition(deferred.jobs.isEmpty && bound.imageBindings.isEmpty && !linked.fileSubmitting)
  linked.apply(SessionEvent(fileSourceBinding:first,generation:bound.gen,kind:13))
  linked.sendImage(URL(fileURLWithPath:"/synthetic/source.png"))
  linked.apply(SessionEvent(fileSourceBinding:second,generation:bound.gen,kind:13))
  deferred.finish(.success(thumb));precondition(bound.imageBindings.isEmpty && bound.operations.isEmpty && !linked.fileSubmitting)
  linked.sendImage(URL(fileURLWithPath:"/synthetic/source.png"),selection:linked.captureImageSelection()!);deferred.finish(.success(thumb))
  precondition(bound.imageBindings == [second] && bound.operations.isEmpty)
  linked.apply(SessionEvent(fileBinding:FileBinding(generation:bound.gen,nativeGeneration:1,peer:peer,transfer:bound.request,context:12),generation:bound.gen,kind:11,peerID:peer,transfer:bound.request,fileState:4,direction:1,attribute:0x01000001))
  let boundPanel=linked.captureImageSelection()!
  linked.disconnect();linked.apply(SessionEvent(generation:bound.gen,kind:10));linked.connect()
  linked.apply(SessionEvent(generation:bound.gen,kind:2,peerID:peer));linked.apply(SessionEvent(generation:bound.gen,kind:4))
  linked.apply(SessionEvent(fileSourceBinding:FileSourceBinding(generation:bound.gen,nativeGeneration:2,peer:peer,context:13),generation:bound.gen,kind:13))
  linked.sendImage(URL(fileURLWithPath:"/synthetic/source.png"),selection:boundPanel)
  precondition(deferred.jobs.isEmpty && bound.imageBindings == [second])
  let legacy=ImageFakeClient(), legacyImages=FakeImages(), legacyModel=ChatModel(client:legacy,images:legacyImages)
  legacyModel.connect();legacyModel.apply(SessionEvent(generation:legacy.gen,kind:4,exitCode:1))
  let legacyPanel=legacyModel.captureImageSelection()!
  legacyModel.disconnect();legacyModel.apply(SessionEvent(generation:legacy.gen,kind:10));legacyModel.connect()
  legacyModel.apply(SessionEvent(generation:legacy.gen,kind:4,exitCode:1))
  legacyModel.sendImage(URL(fileURLWithPath:"/synthetic/source.png"),selection:legacyPanel)
  precondition(legacyImages.jobs.isEmpty && legacy.operations.isEmpty && !legacyModel.fileSubmitting)
  legacyModel.sendImage(URL(fileURLWithPath:"/synthetic/source.png"),selection:legacyModel.captureImageSelection()!)
  legacyImages.finish(.success(thumb));precondition(legacy.operations == [5])
  legacyModel.shutdown();linked.shutdown()
  print("PASS bound image selection rejects same-generation replaced context and uses explicit image source API")
  print("PASS image model: no auto-preview before save, lower-level failure, stale selection/decode across disconnect/reconnect/shutdown, ordinary PNG and 16-entry/16MiB cache eviction")
 }
}
