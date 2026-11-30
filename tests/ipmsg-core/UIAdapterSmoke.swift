import Foundation
@main struct Smoke {
 static func main() {
  let client = SessionTransport()
  precondition(!client.supportsTextSend)
  var complete = false
  client.connect("invalid-ip") { gen, result in precondition(gen == 0 && result == 1); complete = true }
  let deadline = Date().addingTimeInterval(3)
  while !complete && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
  precondition(complete)
  client.close()
  print("PASS original-core UI adapter: invalid address rejected before Prepare; sends disabled until correlated events")
 }
}
