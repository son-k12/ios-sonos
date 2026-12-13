import Foundation
import WebKit

final class AdBlockProEngine {
    static let shared = AdBlockProEngine()
    private let identifier = "Os.Son.trinhduyetweb.adblock.rules.v1"

    private let baseRulesJSON: String = """
    [
      {
        "trigger": {
          "url-filter": ".*(doubleclick\\\\.net|googlesyndication\\\\.com|googleadservices\\\\.com|adnxs\\\\.com|taboola\\\\.com|outbrain\\\\.com|adsafeprotected\\\\.com|pubmatic\\\\.com|criteo\\\\.com|scorecardresearch\\\\.com).*"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": ".*",
          "resource-type": ["popup"]
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": ".*",
          "load-type": ["third-party"],
          "url-filter-is-case-sensitive": false
        },
        "action": {
          "type": "css-display-none",
          "selector": ".ad-banner, .adsbygoogle, [id^='google_ads_'], [class*='sponsored-ad'], .popup-overlay-ad"
        }
      }
    ]
    """

    func compileRules(exceptions: [String], completion: @escaping (WKContentRuleList?) -> Void) {
        var combinedRules = baseRulesJSON
        if !exceptions.isEmpty {
            let escapedHosts = exceptions.map { NSRegularExpression.escapedPattern(for: $0) }
            let ignoreRule = """
            ,
            {
              "trigger": {
                "url-filter": ".*",
                "if-domain": [\(escapedHosts.map { "\"*\($0)\"" }.joined(separator: ","))]
              },
              "action": { "type": "ignore-previous-rules" }
            }
            """
            combinedRules = String(combinedRules.dropLast()) + ignoreRule + "]"
        }

        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: identifier,
            encodedContentRuleList: combinedRules
        ) { ruleList, _ in
            DispatchQueue.main.async {
                completion(ruleList)
            }
        }
    }

    func removeRules(from userContentController: WKUserContentController) {
        userContentController.removeAllContentRuleLists()
    }
}
