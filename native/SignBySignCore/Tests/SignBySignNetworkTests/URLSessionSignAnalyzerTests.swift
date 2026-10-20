import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
import SignBySignCore
@testable import SignBySignNetwork

final class URLSessionSignAnalyzerTests: XCTestCase {
    private let id = UUID(uuidString: "9ca9eaae-7a80-4c31-a6c8-d1c223a4bb6b")!

    func testMultipartUploadAndValidatedBilingualResponse() async throws {
        let response = """
        {"schemaVersion":1,"requestId":"\(id.uuidString)","found":true,"korean":"금연구역",\
        "categoryID":"safety","alternatives":[],"uncertain":false,"uncertaintyReason":"",\
        "localized":{"en":{"meaning":"No smoking area","context":"Do not smoke here."},\
        "ja":{"meaning":"禁煙エリア","context":"ここでは喫煙できません。"}}}
        """
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v1/sign-analyses")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
            let body = try XCTUnwrap(request.httpBody ?? Self.readBodyStream(request.httpBodyStream))
            let text = String(decoding: body, as: UTF8.self)
            XCTAssertTrue(text.contains("name=\"requestId\""))
            XCTAssertTrue(text.contains(self.id.uuidString))
            XCTAssertTrue(text.contains("[\"en\",\"ja\"]"))
            XCTAssertTrue(text.contains("name=\"image\"; filename=\"sign.jpg\""))
            return (200, Data(response.utf8))
        }
        let result = try await adapter().analyze(request())
        XCTAssertEqual(result.requestID, id)
        XCTAssertEqual(result.korean, "금연구역")
        XCTAssertEqual(result.category, .safety)
        XCTAssertEqual(result.localized[.ja]?.meaning, "禁煙エリア")
    }

    func testMismatchedIDAndUnknownCategoryAreRejected() async throws {
        for json in [
            "{\"schemaVersion\":1,\"requestId\":\"\(UUID())\",\"found\":false,\"korean\":\"\",\"categoryID\":\"unknown\",\"alternatives\":[],\"uncertain\":true,\"uncertaintyReason\":\"none\",\"localized\":{\"en\":{\"meaning\":\"\",\"context\":\"\"},\"ja\":{\"meaning\":\"\",\"context\":\"\"}}}",
            "{\"schemaVersion\":1,\"requestId\":\"\(id.uuidString)\",\"found\":true,\"korean\":\"금연구역\",\"categoryID\":\"invented\",\"alternatives\":[],\"uncertain\":true,\"uncertaintyReason\":\"unsure\",\"localized\":{\"en\":{\"meaning\":\"No smoking\",\"context\":\"\"},\"ja\":{\"meaning\":\"禁煙\",\"context\":\"\"}}}",
            "{\"schemaVersion\":1,\"requestId\":\"\(id.uuidString)\",\"found\":false,\"korean\":\"\",\"categoryID\":\"unknown\",\"alternatives\":[\"架空\"],\"uncertain\":true,\"uncertaintyReason\":\"none\",\"localized\":{\"en\":{\"meaning\":\"\",\"context\":\"\"},\"ja\":{\"meaning\":\"\",\"context\":\"\"}}}"
        ] {
            MockURLProtocol.handler = { _ in (200, Data(json.utf8)) }
            do { _ = try await adapter().analyze(request()); XCTFail("Expected invalid response") }
            catch { XCTAssertEqual(error as? SignAnalysisError, .invalidResponse) }
        }
    }

    func testRetryableStatusCodes() async throws {
        for (status, expected) in [(429, SignAnalysisError.rateLimited),
                                   (504, .timedOut), (503, .unavailable), (413, .rejected)] {
            MockURLProtocol.handler = { _ in (status, Data("{}".utf8)) }
            do { _ = try await adapter().analyze(request()); XCTFail("Expected status error") }
            catch { XCTAssertEqual(error as? SignAnalysisError, expected) }
        }
    }

    private func request() -> SignAnalysisRequest {
        SignAnalysisRequest(requestID: id, image: Data([0xff, 0xd8, 0xff, 0xd9]), languages: [.en, .ja])
    }

    private func adapter() -> URLSessionSignAnalyzer {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSessionSignAnalyzer(endpoint: URL(string: "https://example.com/v1/sign-analyses")!,
                                      session: URLSession(configuration: config))
    }

    private static func readBodyStream(_ stream: InputStream?) -> Data? {
        guard let stream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

private final class MockURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, data) = try Self.handler!(request)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status,
                httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}
