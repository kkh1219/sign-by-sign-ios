import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import SignBySignCore

public struct URLSessionSignAnalyzer: SignAnalyzer, @unchecked Sendable {
    private let endpoint: URL
    private let session: URLSession

    /// The endpoint is a trusted gateway. No provider or gateway secret is stored in the app.
    public init(endpoint: URL, session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    public func analyze(_ input: SignAnalysisRequest) async throws -> SignAnalysisResult {
        guard Self.isTrustedEndpoint(endpoint),
              endpoint.path == "/v1/sign-analyses" else { throw SignAnalysisError.unavailable }
        guard !input.image.isEmpty, input.image.count <= 6_000_000,
              !input.languages.isEmpty, Set(input.languages).count == input.languages.count,
              input.visibleTexts.count <= 5,
              input.visibleTexts.allSatisfy({ !$0.isEmpty && $0.count <= 80 &&
                  $0.rangeOfCharacter(from: .alphanumerics) != nil }) else {
            throw SignAnalysisError.rejected
        }
        let boundary = "SignBySign-\(UUID().uuidString)"
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        // A local vision model may need substantially longer than a hosted API.
        request.timeoutInterval = 110
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try multipart(input, boundary: boundary)
        let data: Data
        let response: URLResponse
        do { (data, response) = try await session.data(for: request) }
        catch let error as URLError {
            if Task.isCancelled || error.code == .cancelled { throw CancellationError() }
            switch error.code {
            case .timedOut: throw SignAnalysisError.timedOut
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost:
                throw SignAnalysisError.offline
            default: throw SignAnalysisError.serverFailure
            }
        }
        guard let http = response as? HTTPURLResponse else { throw SignAnalysisError.invalidResponse }
        switch http.statusCode {
        case 200: return try decode(data, request: input)
        case 429: throw SignAnalysisError.rateLimited
        case 504: throw SignAnalysisError.timedOut
        case 503: throw SignAnalysisError.unavailable
        case 400, 413, 415, 422: throw SignAnalysisError.rejected
        default: throw SignAnalysisError.serverFailure
        }
    }

    private static func isTrustedEndpoint(_ endpoint: URL) -> Bool {
        if endpoint.scheme == "https" { return true }
        guard endpoint.scheme == "http", let host = endpoint.host else { return false }
        if ["localhost", "127.0.0.1", "::1"].contains(host) { return true }
        #if DEBUG
        let octets = host.split(separator: ".").compactMap { UInt8($0) }
        guard octets.count == 4 else { return false }
        return octets[0] == 10 || (octets[0] == 172 && (16...31).contains(octets[1]))
            || (octets[0] == 192 && octets[1] == 168)
            || (octets[0] == 169 && octets[1] == 254)
        #else
        return false
        #endif
    }

    private func multipart(_ input: SignAnalysisRequest, boundary: String) throws -> Data {
        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
        }
        field("requestId", input.requestID.uuidString)
        let languages = input.languages.map(\.rawValue)
        guard let languageData = try? JSONSerialization.data(withJSONObject: languages),
              let languageText = String(data: languageData, encoding: .utf8) else {
            throw SignAnalysisError.rejected
        }
        field("targetLanguages", languageText)
        if let focus = input.focusKorean { field("focusKorean", focus) }
        if !input.visibleTexts.isEmpty {
            guard let data = try? JSONSerialization.data(withJSONObject: input.visibleTexts),
                  let text = String(data: data, encoding: .utf8) else {
                throw SignAnalysisError.rejected
            }
            field("visibleTexts", text)
        }
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"image\"; filename=\"sign.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8))
        body.append(input.image)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return body
    }

    private func decode(_ data: Data, request: SignAnalysisRequest) throws -> SignAnalysisResult {
        let dto: ResponseDTO
        do { dto = try JSONDecoder().decode(ResponseDTO.self, from: data) }
        catch { throw SignAnalysisError.invalidResponse }
        guard dto.schemaVersion == 1, dto.requestId == request.requestID,
              dto.korean.count <= 80, (dto.businessName ?? "").count <= 80, dto.alternatives.count <= 5,
              dto.alternatives.allSatisfy({ !$0.isEmpty && $0.count <= 80 }),
              dto.uncertaintyReason.count <= 180,
              Set(dto.localized.keys) == Set(request.languages.map(\.rawValue)) else {
            throw SignAnalysisError.invalidResponse
        }
        let category: SignCategory?
        if dto.categoryID == "unknown" { category = nil }
        else { category = SignCategory(rawValue: dto.categoryID == "health" ? "medical" : dto.categoryID) }
        guard dto.categoryID == "unknown" || category != nil else {
            throw SignAnalysisError.invalidResponse
        }
        var localized: [AppLanguage: SignAnalysisMeaning] = [:]
        for language in request.languages {
            guard let item = dto.localized[language.rawValue],
                  item.meaning.count <= 120, item.context.count <= 240,
                  (item.placeType ?? "").count <= 100, (item.evidence ?? "").count <= 240 else {
                throw SignAnalysisError.invalidResponse
            }
            if dto.found && item.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw SignAnalysisError.invalidResponse
            }
            localized[language] = SignAnalysisMeaning(meaning: item.meaning, context: item.context,
                placeType: item.placeType ?? "", evidence: item.evidence ?? "")
        }
        if dto.found {
            guard dto.korean.rangeOfCharacter(from: .alphanumerics) != nil,
                  (dto.businessName ?? "").isEmpty ||
                    dto.businessName?.rangeOfCharacter(from: .alphanumerics) != nil,
                  (category != nil || dto.uncertain) else { throw SignAnalysisError.invalidResponse }
        } else {
            guard dto.korean.isEmpty, (dto.businessName ?? "").isEmpty,
                  category == nil, dto.alternatives.isEmpty,
                  dto.uncertain,
                  localized.values.allSatisfy({ $0.meaning.isEmpty && $0.context.isEmpty }) else {
                throw SignAnalysisError.invalidResponse
            }
        }
        return SignAnalysisResult(requestID: dto.requestId, found: dto.found, korean: dto.korean,
                                  category: category, alternatives: dto.alternatives,
                                  uncertain: dto.uncertain, uncertaintyReason: dto.uncertaintyReason,
                                  localized: localized, businessName: dto.businessName ?? "")
    }
}

private struct ResponseDTO: Decodable {
    struct Meaning: Decodable {
        let meaning: String
        let context: String
        let placeType: String?
        let evidence: String?
    }
    let schemaVersion: Int
    let requestId: UUID
    let found: Bool
    let korean: String
    let businessName: String?
    let categoryID: String
    let alternatives: [String]
    let uncertain: Bool
    let uncertaintyReason: String
    let localized: [String: Meaning]
}
