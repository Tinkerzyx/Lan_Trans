import Foundation
import Dispatch
import Darwin
func check(_ value: @autoclosure () -> Bool, _ label: String) { if !value() { fatalError(label) } }
func make() -> OpaquePointer {
    var out: OpaquePointer?
    check(LT_ICCreate(&out) == 0 && out != nil, "Create")
    return out!
}
func prepare(_ handle: OpaquePointer, _ path: String) -> Int32 {
    let bytes=Array(path.utf8)
    return bytes.withUnsafeBufferPointer { LT_ICTestPrepare(handle,$0.baseAddress,UInt32($0.count)) }
}
func identity(_ handle: OpaquePointer) -> Data {
    var bytes=[UInt8](repeating:0,count:68),n:UInt32=0
    check(bytes.withUnsafeMutableBufferPointer{LT_ICCopyIdentity(handle,$0.baseAddress,68,&n)} == 0 && n == 68,"Bound original engine identity")
    return Data(bytes)
}
func publicKey(_ handle: OpaquePointer) -> Data {
    var n:UInt32=0
    check(LT_ICCopyPublicKey(handle,nil,0,&n) == 3 && n > 0 && n <= 4096,"Query public key")
    var bytes=[UInt8](repeating:0,count:Int(n))
    check(bytes.withUnsafeMutableBufferPointer{LT_ICCopyPublicKey(handle,$0.baseAddress,UInt32($0.count),&n)} == 0,"Existing Store key")
    return Data(bytes.prefix(Int(n)))
}
func read(_ handle: OpaquePointer) -> (Int32,LT_ICEvent2,String,String,String) {
    var event=LT_ICEvent2(),n:UInt32=0
    var bytes=[UInt8](repeating:0,count:65536)
    let result=bytes.withUnsafeMutableBufferPointer{LT_ICRead2(handle,&event,$0.baseAddress,UInt32($0.count),&n)}
    if result != 0 { return (result,event,"","","") }
    check(event.struct_size == 64 && event.abi_version == 2,"Explicit V2 layout")
    let a=Int(event.code_length),b=a+Int(event.text_length),c=b+Int(event.peer_length)
    check(c == Int(n),"Copied spans")
    return (result,event,String(decoding:bytes[0..<a],as:UTF8.self),String(decoding:bytes[a..<b],as:UTF8.self),String(decoding:bytes[b..<c],as:UTF8.self))
}
func take(_ handle: OpaquePointer) -> (LT_ICEvent2,String,String,String) {
    let value=read(handle);check(value.0 == 0,"Read V2")
    check(LT_ICPop2(handle,value.1.generation,value.1.sequence) == 0,"Exact event consumption")
    return (value.1,value.2,value.3,value.4)
}
func callback(_ handle:OpaquePointer,_ text:String,_ delay:UInt32=0,_ generation:UInt64=1) {
    let bytes=Array(text.utf8)
    check(bytes.withUnsafeBufferPointer{LT_ICTestCallback(handle,delay,generation,$0.baseAddress,UInt32($0.count))} == 0,"Host callback")
}
let root=FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("LanTrans-core-E2-"+UUID().uuidString)
try FileManager.default.createDirectory(at:root,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
defer { try? FileManager.default.removeItem(at:root) }
let resolved=realpath(root.path,nil)!
let canonicalRoot=String(cString:resolved);free(resolved)
let store=canonicalRoot+"/same-store"
// Optional trace pressure must never trip the business overflow/close policy.
let traceCore=make()
LT_ICTestPause()
for _ in 0..<1000 {check(LT_ICTestTrace(traceCore)==0,"Trace injection")}
var traceCount:UInt32=0,traceBytes:UInt32=0
LT_ICTestPending(traceCore,&traceCount,&traceBytes);check(traceCount==32,"Trace has smaller independent admission budget")
callback(traceCore,"business-survives-trace-pressure")
LT_ICTestResume();LT_ICTestDrain()
var businessSeen=false
while true {let row=read(traceCore);if row.0==4 {break};check(row.0==0,"Trace pressure cannot close runtime");if row.2=="provider_notice" {businessSeen=true};check(LT_ICPop2(traceCore,row.1.generation,row.1.sequence)==0,"Trace drain")}
check(businessSeen,"Business notification survives trace pressure")
check(LT_ICTestTrace(traceCore)==0,"Report lost traces");LT_ICTestDrain()
let traceRecord=take(traceCore);let traceJSON=try! JSONSerialization.jsonObject(with:Data(traceRecord.2.utf8)) as! [String:Any]
check((traceJSON["facade_dropped"] as! NSNumber).uint64Value==968,"Trace loss explicitly reported")
LT_ICFree(traceCore)
let first=make(),second=make()
check(LT_ICPrepare(first) == 5,"Test library cannot open production providers")
check(prepare(first,"relative") == 6,"Provider failure rolls back lease")
let failed=take(first);check(failed.0.status == 6 && failed.1 == "provider_prepare_failed" && failed.2 == "storage_unsafe","Stable provider failure reason without personal paths")
let preparedStatus=prepare(first,store)
check(preparedStatus == 0,"Test provider binds actual existing Store implementation, status=\(preparedStatus)")
let ready=take(first);check(ready.0.kind == 6 && ready.1 == "providers_ready","Prepared event")
check(identity(first) == Data(("LT3-"+String(repeating:"a",count:64)).utf8),"Provider token reached original MessageCenter")
let before=publicKey(first)
check(prepare(second,canonicalRoot+"/must-not-create") == 7,"Only one prepared owner")
check(!FileManager.default.fileExists(atPath:canonicalRoot+"/must-not-create"),"No second Store side effects")
check(LT_ICStart(first) == 5,"Prepared identity does not enable legacy network/storage")
_ = take(first)
callback(first,"完整原因 中文👋")
LT_ICTestDrain()
let notice=take(first);check(notice.1 == "provider_notice" && notice.2 == "完整原因 中文👋","Host text no longer discarded")
let body=Array("正文 中文👋".utf8)
check(body.withUnsafeBufferPointer{LT_ICTestMessage(first,$0.baseAddress,UInt32($0.count))} == 0,"Original host message callback")
LT_ICTestDrain()
var legacy=LT_ICEvent(),needed:UInt32=123
check(LT_ICRead(first,&legacy,nil,0,&needed) == 5 && needed == 0,"V1 cannot hide message trust status")
let message=take(first)
check(message.0.kind == 3 && message.0.status == 5 && message.2 == "正文 中文👋" && message.3 == "LT3-"+String(repeating:"a",count:64),"Explicit peer and unverified status")
// Deterministic last-event race: both readers obtain the same ticket, the
// first consumes it, and the second must observe EMPTY rather than fail.
callback(first,"last-event")
LT_ICTestDrain()
let ticketA=read(first),ticketB=read(first)
check(ticketA.0 == 0 && ticketB.0 == 0 && ticketA.1.sequence == ticketB.1.sequence,"Two readers share last ticket")
check(LT_ICPop2(first,ticketA.1.generation,ticketA.1.sequence) == 0,"First reader consumes last event")
check(LT_ICPop2(first,ticketB.1.generation,ticketB.1.sequence) == 4,"Second reader sees consumed-last-event EMPTY")
check(read(first).0 == 4,"No duplicate event after last-ticket race")
DispatchQueue.concurrentPerform(iterations:64){callback(first,"并发\($0)")}
LT_ICTestDrain()
let lock=NSLock();var received=Set<String>()
DispatchQueue.concurrentPerform(iterations:4){ _ in
    for _ in 0..<256 {
        let value=read(first)
        if value.0 == 4 { break }
        check(value.0 == 0,"Concurrent read")
        let status=LT_ICPop2(first,value.1.generation,value.1.sequence)
        if status == 4 { break } // Another reader consumed the final event.
        if status == 5 { continue }
        check(status == 0,"Concurrent exact pop")
        lock.lock();check(received.insert(value.3).inserted,"Consume once");lock.unlock()
    }
}
check(received == Set((0..<64).map{"并发\($0)"}),"All worker events serialized exactly once")
let callbackTarget=LT_ICTestCompleted()+2
check(LT_ICTestDelayedSubscription(first,40) == 0,"Capture actual immutable subscription before Stop")
callback(first,"old owner",40)
check(LT_ICStop(first) == 0,"Stop releases provider lease")
let stopped=take(first);check(stopped.0.kind == 5 && stopped.0.generation == 2,"Stop generation")
check(prepare(second,store) == 0,"Next owner uses same Store path")
_ = take(second)
check(publicKey(second) == before,"Key reused, no second key namespace")
LT_ICFree(first)
let deadline=Date().addingTimeInterval(2)
while LT_ICTestCompleted()<callbackTarget && Date()<deadline { Thread.sleep(forTimeInterval:0.001) }
check(LT_ICTestCompleted()>=callbackTarget,"Delayed callback actually executed")
LT_ICTestDrain()
check(read(second).0 == 4,"Late closed-owner callback cannot enter new owner")
check(LT_ICStop(second) == 0,"Stop second owner");LT_ICFree(second)
let overflow=make()
for _ in 0..<72 { callback(overflow,String(repeating:"x",count:60000)) }
LT_ICTestDrain()
let terminal=take(overflow);check(terminal.0.status == 2 && terminal.1 == "event_overflow","Explicit bounded callback failure")
check(LT_ICStart(overflow) == 5,"Overflow closes admission");LT_ICFree(overflow)
print("PASS providers: isolated existing Store/key reuse, original LT3 binding, single owner, full V2 text/peer/status, concurrent exact events, Stop/Free late callback isolation")

// Deterministic pending-admission tests: hold the actual core work queue, so
// no callback can drain and hide an unbounded dispatch backlog.
for byteBudget in [false,true] {
    let bounded=make()
    LT_ICTestPause()
    let payload=byteBudget ? String(repeating:"x",count:60000) : "x"
    for _ in 0..<256 { callback(bounded,payload) }
    var count:UInt32=0,bytes:UInt32=0
    LT_ICTestPending(bounded,&count,&bytes)
    let expected:UInt32=byteBudget ? 17 : 128
    check(count == expected && bytes <= 1024*1024,"Pending admission bounded before queue resumes")
    LT_ICTestResume();LT_ICTestDrain()
    LT_ICTestPending(bounded,&count,&bytes)
    check(count == 0 && bytes == 0,"Every accepted reservation returned after overflow/drain")
    let error=take(bounded)
    check(error.0.status == 2 && error.1 == "event_overflow","One explicit terminal admission failure")
    check(read(bounded).0 == 2,"Terminal state remains explicit after consuming overflow event")
    LT_ICFree(bounded)
}
let stoppedAdmission=make()
check(LT_ICStop(stoppedAdmission) == 0,"Close admission")
_ = take(stoppedAdmission)
LT_ICTestPause()
for _ in 0..<256 { callback(stoppedAdmission,"late") }
var pendingCount:UInt32=0,pendingBytes:UInt32=0
LT_ICTestPending(stoppedAdmission,&pendingCount,&pendingBytes)
check(pendingCount == 0 && pendingBytes == 0,"Stopped owner queues no delayed work")
LT_ICTestResume();LT_ICTestDrain();LT_ICFree(stoppedAdmission)
print("PASS B1: suspended-queue count/byte admission, budget release, fixed subscription generation and closed-owner rejection")

func setProfile(_ handle:OpaquePointer,_ name:String)->Int32 {
    let bytes=Array(name.utf8)
    return bytes.withUnsafeBufferPointer{LT_ICSetProfile(handle,$0.baseAddress,UInt32($0.count))}
}
func entry(_ handle:OpaquePointer)->Data {
    var n:UInt32=0
    check(LT_ICCopyEntryProfile(handle,nil,0,&n) == 3 && n>0,"Original entry encoder capacity query")
    var bytes=[UInt8](repeating:0,count:Int(n))
    check(bytes.withUnsafeMutableBufferPointer{LT_ICCopyEntryProfile(handle,$0.baseAddress,UInt32($0.count),&n)} == 0,"Original entry encoder with injected Config")
    return Data(bytes.prefix(Int(n)))
}
let profileA=make(),profileB=make()
check(setProfile(profileA,"LanTrans 甲👋") == 0 && setProfile(profileB,"LanTrans 乙") == 0,"Separate session profiles")
check(setProfile(profileA,"bad\nname") == 1,"Control characters cannot enter discovery metadata")
check(entry(profileA).range(of:Data("NN:LanTrans 甲👋".utf8)) != nil,"Original UTF8 entry uses LanTrans profile")
check(entry(profileB).range(of:Data("NN:LanTrans 乙".utf8)) != nil,"Second Config independent")
check(LT_ICTestAddUser(profileA) == 0,"Actual original UserManager append")
LT_ICTestDrain()
let usersChanged=take(profileA);check(usersChanged.1 == "users_changed","Original notification now session host event")
var usersA:UInt32=0,usersB:UInt32=0,blockedA:UInt32=0,blockedB:UInt32=0
check(LT_ICTestContext(profileA,&usersA,&blockedA) == 0 && LT_ICTestContext(profileB,&usersB,&blockedB) == 0,"Context ownership")
check(usersA == 1 && usersB == 0 && blockedA == 4 && blockedB == 4,"Global singleton and legacy persistence disabled")
check(LT_ICStop(profileA) == 0,"Drop Config/users ownership on stop")
check(setProfile(profileA,"late") == 5,"Stopped context rejects profile")
check(entry(profileB).range(of:Data("NN:LanTrans 乙".utf8)) != nil,"Stopping first does not mutate other Config")
LT_ICFree(profileA);LT_ICFree(profileB)
print("PASS B2: original discovery encoder injected Config, isolated UserManager, host notifications, forbidden global/persistence paths")
