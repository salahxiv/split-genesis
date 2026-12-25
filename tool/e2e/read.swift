// Prints the text in a picture, line by line.
import Foundation
import Vision

let request = VNRecognizeTextRequest()
request.recognitionLanguages = ["en-US", "de-DE"]
request.recognitionLevel = .fast
let picture = URL(fileURLWithPath: CommandLine.arguments[1])
try VNImageRequestHandler(url: picture).perform([request])
for line in request.results ?? [] {
  print(line.topCandidates(1).first?.string ?? "")
}
