import Foundation
import ImageIO
import Vision

struct PhotoCase: Decodable { let id: String }
let manifest = CommandLine.arguments[1]
let photoRoot = CommandLine.arguments[2]
let cases = try JSONDecoder().decode([PhotoCase].self, from: Data(contentsOf: URL(fileURLWithPath: manifest)))
var output: [String: [String]] = [:]
for item in cases {
    let url = URL(fileURLWithPath: "\(photoRoot)/\(item.id).jpg")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    let preferred = ["ko-KR", "en-US", "zh-Hant", "zh-Hans"]
    let supported = try request.supportedRecognitionLanguages()
    request.recognitionLanguages = preferred.filter(supported.contains)
    try VNImageRequestHandler(cgImage: image).perform([request])
    var seen = Set<String>()
    var texts: [String] = []
    for observation in request.results ?? [] {
        guard let candidate = observation.topCandidates(1).first, candidate.confidence >= 0.4 else { continue }
        let value = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.count <= 80, value.rangeOfCharacter(from: .alphanumerics) != nil,
              seen.insert(value).inserted else { continue }
        texts.append(value)
        if texts.count == 5 { break }
    }
    output[item.id] = texts
}
let data = try JSONSerialization.data(withJSONObject: output, options: [.sortedKeys, .prettyPrinted])
FileHandle.standardOutput.write(data)
