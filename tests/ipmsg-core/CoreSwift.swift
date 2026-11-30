import Foundation
func need(_ value: @autoclosure () -> Bool, _ message: String) {
    if !value() { fatalError(message) }
}
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let fixture = try JSONSerialization.jsonObject(with: data) as! [String: Any]
let offers = fixture["offers"] as! [[String: Any]]
need(offers.count == 6, "Expected six real Windows legacy references")
var handle: OpaquePointer?
need(LT_ICCreate(&handle) == 0 && handle != nil, "Create extracted core")
defer { LT_ICFree(handle) }
func readEvent() -> (LT_ICEvent, String)? {
    var event = LT_ICEvent(), length: UInt32 = 0
    var bytes = [UInt8](repeating: 0, count: 1024)
    let status = bytes.withUnsafeMutableBufferPointer {
        LT_ICRead(handle, &event, $0.baseAddress, UInt32($0.count), &length)
    }
    if status == 4 { return nil }
    need(status == 0, "Read copied event")
    let text = String(bytes: bytes.prefix(Int(length)), encoding: .utf8)!
    need(LT_ICPop(handle, event.generation) == 0, "Consume event")
    return (event, text)
}
for row in offers {
    let bytes = Data(base64Encoded: row["base64"] as! String)!
    let status = bytes.withUnsafeBytes {
        LT_ICParseOffers(handle, $0.bindMemory(to: UInt8.self).baseAddress, UInt32($0.count))
    }
    need(status == 0, "Upstream parse of \(row["name"]!)")
    let expected = row["files"] as! [[String: Any]]
    for file in expected {
        guard let (event, name) = readEvent() else { fatalError("Missing offer event") }
        need(event.kind == 2 && name == file["name"] as! String, "Original names through C to Swift")
        need(event.size == (file["size"] as! NSNumber).uint64Value, "64-bit size")
        need(event.file_id == (file["id"] as! NSNumber).uint32Value, "File ID")
        need(event.file_type == (file["type"] as! NSNumber).uint32Value, "Original attachment type")
    }
    need(readEvent() == nil, "No extra/old events")
}
for payload in [Data([0xff]), Data("broken".utf8), Data("1:ok.txt:0:6553f100:1:\u{7}broken".utf8), Data([0])] {
    let status = payload.withUnsafeBytes {
        LT_ICParseOffers(handle, $0.bindMemory(to: UInt8.self).baseAddress, UInt32($0.count))
    }
    need(status != 0 && readEvent() == nil, "Invalid input cannot publish partial events")
}
for _ in 0..<128 { need(LT_ICStart(handle) == 5, "Provider gate before upstream startup") }
need(LT_ICStart(handle) == 2, "Bounded queue")
for _ in 0..<128 {
    guard let (event, text) = readEvent() else { fatalError("Missing blocked event") }
    need(event.kind == 1 && text == "network_not_ready", "Real upstream gated start event")
}
need(readEvent() == nil, "Queue drained")
need(LT_ICStart(handle) == 5, "Pending event before stop")
need(LT_ICStop(handle) == 0, "Stop offline core")
need(LT_ICPop(handle, 1) == 5, "Stale generation cannot consume stopped event")
let stopped = readEvent()!
need(stopped.0.kind == 5 && stopped.0.generation == 2, "Stop invalidates queued generation")
need(LT_ICStop(handle) == 0 && readEvent() == nil, "Idempotent stop")
let afterStop = Data("1:ok.txt:0:6553f100:1:\u{7}".utf8)
need(afterStop.withUnsafeBytes { LT_ICParseOffers(handle, $0.bindMemory(to: UInt8.self).baseAddress, UInt32($0.count)) } == 5, "Stopped handle rejects new work")
var other: OpaquePointer?
need(LT_ICCreate(&other) == 0 && LT_ICStart(other) == 5, "Separate owner remains independent")
LT_ICFree(other)
print("PASS Swift: 6 Windows offer references, UTF-8/64-bit events, no partial events, provider gate and bounded queue")
