import Foundation

public struct NearbyBusinessCandidate: Equatable, Sendable {
    public let id: String
    public let name: String
    public let distanceMeters: Double
    public let category: SignCategory?

    public init(id: String, name: String, distanceMeters: Double, category: SignCategory?) {
        self.id = id
        self.name = name
        self.distanceMeters = distanceMeters
        self.category = category
    }
}

public enum NearbyCategoryAgreement: Equatable, Sendable {
    case agrees, suggests, conflicts, unclassified
}

public enum NearbyBusinessDecision: Equatable, Sendable {
    case noMatch
    case ambiguous(ids: [String])
    case match(id: String, category: SignCategory?, agreement: NearbyCategoryAgreement)
}

/// Combines a photographed name with nearby map results without treating a nearby branch as proof.
public struct NearbyBusinessMatcher: Sendable {
    public let maximumDistanceMeters: Double

    public init(maximumDistanceMeters: Double = 150) {
        self.maximumDistanceMeters = maximumDistanceMeters
    }

    public func match(photographedName: String, visualCategory: SignCategory?,
                      candidates: [NearbyBusinessCandidate]) -> NearbyBusinessDecision {
        let wanted = Self.normalized(photographedName)
        guard wanted.count >= 2 else { return .noMatch }
        let matching = candidates.filter { candidate in
            guard candidate.distanceMeters.isFinite, candidate.distanceMeters >= 0,
                  candidate.distanceMeters <= maximumDistanceMeters else { return false }
            let actual = Self.normalized(candidate.name)
            if actual == wanted { return true }
            guard wanted.count >= 3, actual.hasPrefix(wanted) else { return false }
            let suffix = String(actual.dropFirst(wanted.count))
            return !suffix.isEmpty && (suffix.hasSuffix("점") || suffix.hasSuffix("지점") ||
                                       suffix.hasSuffix("branch") || suffix.hasSuffix("store"))
        }.sorted { $0.distanceMeters < $1.distanceMeters }
        guard !matching.isEmpty else { return .noMatch }
        guard matching.count == 1 else { return .ambiguous(ids: matching.prefix(3).map(\.id)) }
        let item = matching[0]
        let agreement: NearbyCategoryAgreement
        if let mapCategory = item.category {
            if let visualCategory {
                agreement = mapCategory == visualCategory ? .agrees : .conflicts
            } else {
                agreement = .suggests
            }
        } else {
            agreement = .unclassified
        }
        return .match(id: item.id, category: item.category, agreement: agreement)
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .unicodeScalars.filter(CharacterSet.alphanumerics.contains)
            .map(String.init).joined()
    }
}
