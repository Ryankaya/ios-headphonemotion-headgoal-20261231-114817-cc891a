import Foundation

/// Finds the owner's name in a headphone name, such as "Ryan's AirPods Pro", for the back of the shirt.
enum JerseyName {
    static let maxLength = 12

    /// Nil when the name doesn't say whose headphones they are.
    static func from(headphones name: String) -> String? {
        guard let product = name.range(of: "AirPods|Beats|Powerbeats", options: [.regularExpression, .caseInsensitive]) else { return nil }
        var owner = String(name[..<product.lowerBound])
        if owner.trimmingCharacters(in: .whitespaces).isEmpty {
            // "AirPods Pro de Ryan", "AirPods von Ryan"
            guard let link = name.range(of: " (de|von|di|van|da|do|av) ", options: [.regularExpression, .caseInsensitive]) else { return nil }
            owner = String(name[link.upperBound...])
        }
        owner = owner.replacingOccurrences(of: "['’]s?\\s*$", with: "", options: .regularExpression)
        return clean(owner)
    }

    /// Upper case and short enough for a shirt.
    static func clean(_ owner: String) -> String? {
        let words = owner.uppercased().split { !($0.isLetter || $0.isNumber || $0 == "-" || $0 == "'" || $0 == "’") }
        guard let first = words.first else { return nil }
        let full = words.joined(separator: " ")
        return full.count <= maxLength ? full : String(first.prefix(maxLength))
    }
}
