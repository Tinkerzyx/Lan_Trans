import Foundation
@main struct Smoke {
 static func main() {
  let client = SessionTransport()
  precondition(client.supportsTextSend)
  var complete = false
  client.connect("invalid-ip") { gen, result in precondition(gen == 0 && result == 1); complete = true }
  let deadline = Date().addingTimeInterval(3)
  while !complete && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
  precondition(complete)
  var rejected = false
  client.send("draft", generation: 99) { request, result in precondition(request == 0 && result == 5); rejected = true }
  let sendDeadline = Date().addingTimeInterval(3)
  while !rejected && Date() < sendDeadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
  precondition(rejected)
  client.close()
  print("PASS original-core UI adapter: invalid address rejected before Prepare; tracked send capability available")
 }
}
