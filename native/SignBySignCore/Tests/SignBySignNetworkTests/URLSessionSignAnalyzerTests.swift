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
            XCTAssertGreaterThanOrEqual(request.timeoutInterval, 100)
            XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
            let body = try XCTUnwrap(request.httpBody ?? Self.readBodyStream(request.httpBodyStream))
            let text = String(decoding: body, as: UTF8.self)
            XCTAssertTrue(text.contains("name=\"requestId\""))
            XCTAssertTrue(text.contains(self.id.uuidString))
            XCTAssertTrue(text.contains("[\"en\",\"ja\"]"))
            XCTAssertTrue(text.contains("name=\"visibleTexts\""))
            XCTAssertTrue(text.contains("[\"HANJUNGSUN\"]"))
            XCTAssertTrue(text.contains("name=\"image\"; filename=\"sign.jpg\""))
            return (200, Data(response.utf8))
        }
        let result = try await adapter().analyze(SignAnalysisRequest(
            requestID: id, image: Data([0xff, 0xd8, 0xff, 0xd9]),
            languages: [.en, .ja], visibleTexts: ["HANJUNGSUN"]))
        XCTAssertEqual(result.requestID, id)
        XCTAssertEqual(result.korean, "금연구역")
        XCTAssertEqual(result.category, .safety)
        XCTAssertEqual(result.localized[.ja]?.meaning, "禁煙エリア")
    }

    func testMedicalCategoryAndLegacyHealthResponseBothMapToMedical() async throws {
        for categoryID in ["medical", "health"] {
            let response = """
            {"schemaVersion":1,"requestId":"\(id.uuidString)","found":true,"korean":"약국",\
            "categoryID":"\(categoryID)","alternatives":[],"uncertain":false,"uncertaintyReason":"",\
            "localized":{"en":{"meaning":"Pharmacy","context":"Buy medicine here."},\
            "ja":{"meaning":"薬局","context":"薬を買えます。"}}}
            """
            MockURLProtocol.handler = { _ in (200, Data(response.utf8)) }
            let result = try await adapter().analyze(request())
            XCTAssertEqual(result.category, .medical)
        }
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

    func testDecodesSpecificStorefrontEvidenceForNearbyLookup() async throws {
        let response = """
        {"schemaVersion":1,"requestId":"\(id.uuidString)","found":true,"korean":"한복 대여",\
        "businessName":"한복마을","categoryID":"shopping","alternatives":[],"uncertain":false,\
        "uncertaintyReason":"","localized":{\
        "en":{"meaning":"Hanbok rental","context":"Rent traditional clothing here.",\
        "placeType":"Hanbok rental shop","evidence":"Hanbok outfits are displayed beside the sign."},\
        "ja":{"meaning":"韓服レンタル","context":"伝統衣装を借りられます。",\
        "placeType":"韓服レンタル店","evidence":"看板の横に韓服が展示されています。"}}}
        """
        MockURLProtocol.handler = { _ in (200, Data(response.utf8)) }
        let result = try await adapter().analyze(request())
        XCTAssertEqual(result.businessName, "한복마을")
        XCTAssertEqual(result.localized[.en]?.placeType, "Hanbok rental shop")
        XCTAssertEqual(result.localized[.ja]?.evidence, "看板の横に韓服が展示されています。")
    }

    func testAcceptsLatinOnlyStorefrontForBusinessLookup() async throws {
        let response = """
        {"schemaVersion":1,"requestId":"\(id.uuidString)","found":true,"korean":"GS25",\
        "businessName":"GS25","categoryID":"shopping","alternatives":[],"uncertain":false,\
        "uncertaintyReason":"","localized":{\
        "en":{"meaning":"Convenience store","context":"Buy snacks here.",\
        "placeType":"Convenience store","evidence":"The GS25 sign is visible."},\
        "ja":{"meaning":"コンビニ","context":"軽食を買えます。",\
        "placeType":"コンビニ","evidence":"GS25の看板が見えます。"}}}
        """
        MockURLProtocol.handler = { _ in (200, Data(response.utf8)) }
        let result = try await adapter().analyze(request())
        XCTAssertEqual(result.businessName, "GS25")
        XCTAssertEqual(result.category, .shopping)
    }

    func testRetryableStatusCodes() async throws {
        for (status, expected) in [(429, SignAnalysisError.rateLimited),
                                   (504, .timedOut), (503, .unavailable), (413, .rejected)] {
            MockURLProtocol.handler = { _ in (status, Data("{}".utf8)) }
            do { _ = try await adapter().analyze(request()); XCTFail("Expected status error") }
            catch { XCTAssertEqual(error as? SignAnalysisError, expected) }
        }
    }

    func testPrivateLANHTTPIsAllowedOnlyForLocalDebugDemo() async throws {
        let response = """
        {"schemaVersion":1,"requestId":"\(id.uuidString)","found":false,"korean":"",\
        "categoryID":"unknown","alternatives":[],"uncertain":true,"uncertaintyReason":"none",\
        "localized":{"en":{"meaning":"","context":""},"ja":{"meaning":"","context":""}}}
        """
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.host, "192.168.10.77")
            XCTAssertEqual(request.url?.query, "demo=temporary")
            return (200, Data(response.utf8))
        }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let adapter = URLSessionSignAnalyzer(
            endpoint: URL(string: "http://192.168.10.77:8787/v1/sign-analyses?demo=temporary")!,
            session: URLSession(configuration: config))
        #if DEBUG
        let result = try await adapter.analyze(request())
        XCTAssertFalse(result.found)
        #else
        do { _ = try await adapter.analyze(request()); XCTFail("Expected unavailable") }
        catch { XCTAssertEqual(error as? SignAnalysisError, .unavailable) }
        #endif
    }

    func testPublicHTTPIsRejectedWithoutSendingPhoto() async throws {
        MockURLProtocol.handler = { _ in XCTFail("Photo must not be sent over public HTTP"); return (200, Data()) }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let adapter = URLSessionSignAnalyzer(
            endpoint: URL(string: "http://example.com/v1/sign-analyses")!,
            session: URLSession(configuration: config))
        do { _ = try await adapter.analyze(request()); XCTFail("Expected unavailable") }
        catch { XCTAssertEqual(error as? SignAnalysisError, .unavailable) }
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
