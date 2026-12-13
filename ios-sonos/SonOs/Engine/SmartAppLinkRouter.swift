import Foundation
import UIKit

enum SmartAppRouteDecision {
    case openInSonOs
    case openInExternalApp(URL, SmartAppRule)
    case promptUser(URL, SmartAppRule)
}

final class SmartAppLinkRouter {
    static let shared = SmartAppLinkRouter()

    func evaluate(url: URL, rules: [SmartAppRule], enabled: Bool) -> SmartAppRouteDecision {
        guard enabled, let host = url.host?.lowercased() else {
            return .openInSonOs
        }

        guard let matchedRule = rules.first(where: { rule in
            rule.domains.contains { domain in
                host == domain || host.hasSuffix(".\(domain)") || url.absoluteString.lowercased().contains(domain)
            }
        }) else {
            return .openInSonOs
        }

        switch matchedRule.preference {
        case .alwaysSonOs:
            return .openInSonOs
        case .alwaysApp:
            if let deepURL = buildExternalURL(from: url, rule: matchedRule),
               UIApplication.shared.canOpenURL(deepURL) {
                return .openInExternalApp(deepURL, matchedRule)
            }
            return .openInSonOs
        case .ask:
            return .promptUser(url, matchedRule)
        }
    }

    func buildExternalURL(from webURL: URL, rule: SmartAppRule) -> URL? {
        if rule.id == "youtube" {
            let clean = webURL.absoluteString.replacingOccurrences(of: "https://", with: "youtube://")
                .replacingOccurrences(of: "http://", with: "youtube://")
            return URL(string: clean)
        }
        return webURL
    }
}
