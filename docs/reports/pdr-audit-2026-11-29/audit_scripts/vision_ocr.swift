import Foundation
import Vision
import ImageIO
let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.recognitionLanguages = ["en-US"]
request.usesLanguageCorrection = false
request.minimumTextHeight = 0.0005
var output: [[String: Any]] = []
for path in CommandLine.arguments.dropFirst() {
 do {
  let url = URL(fileURLWithPath: path)
  let handler = VNImageRequestHandler(url: url)
  try handler.perform([request])
  let rows = (request.results ?? []).map { observation -> [String: Any] in
   let rect = observation.boundingBox
   let candidate = observation.topCandidates(1).first!
   return ["text":candidate.string,"confidence":candidate.confidence,"x":rect.minX,"y":1-rect.maxY,"w":rect.width,"h":rect.height]
  }
  output.append(["path":path,"observations":rows])
 } catch { output.append(["path":path,"error":String(describing:error)]) }
}
let data=try JSONSerialization.data(withJSONObject:output,options:[.prettyPrinted,.sortedKeys])
FileHandle.standardOutput.write(data)
