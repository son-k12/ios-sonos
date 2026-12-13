import Foundation
import Network
import WebKit

enum BrowserLoadErrorType: String {
    case dnsFailure = "Lỗi phân giải DNS"
    case sslFailure = "Lỗi chứng chỉ SSL/TLS"
    case serverFailure = "Lỗi máy chủ đích"
    case connectionFailure = "Lỗi kết nối mạng"
    case phishingBlocked = "Website bị chặn bởi Security Core"
}

struct SecurityInspectionResult {
    let isHTTPS: Bool
    let tlsVersion: String
    let certificateSubject: String
    let isTrusted: Bool
    let warningMessage: String?
}

final class SecurityCore {
    static let shared = SecurityCore()

    private let knownPhishingPatterns: [String] = [
        "login-verify-account-secure",
        "update-banking-auth-now",
        "free-crypto-airdrop-claim",
        "apple-id-locked-verify"
    ]

    func upgradeToHTTPSIfNeeded(_ url: URL, httpsFirst: Bool) -> URL {
        guard httpsFirst, url.scheme?.lowercased() == "http" else { return url }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.scheme = "https"
        return components?.url ?? url
    }

    func isPotentialPhishingOrMalware(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return knownPhishingPatterns.contains { host.contains($0) }
    }

    func isSuspiciousRedirect(from sourceHost: String?, to targetURL: URL, trustedDomains: [String]) -> Bool {
        guard let targetHost = targetURL.host?.lowercased(),
              let source = sourceHost?.lowercased(),
              !source.isEmpty,
              source != targetHost else {
            return false
        }
        if trustedDomains.contains(where: { targetHost.hasSuffix($0.lowercased()) }) {
            return false
        }
        let adRedirectIndicators = ["click.", "redirect.", "track.", "doubleclick", "adservice"]
        return adRedirectIndicators.contains { targetHost.contains($0) }
    }

    func classifyError(_ error: NSError) -> (BrowserLoadErrorType, String) {
        switch error.code {
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
            return (.dnsFailure, "Không thể phân giải tên miền qua DNS. Hãy thử đổi DNS tùy chỉnh hoặc kiểm tra kết nối.")
        case NSURLErrorServerCertificateUntrusted,
             NSURLErrorServerCertificateHasBadDate,
             NSURLErrorServerCertificateNotYetValid,
             NSURLErrorSecureConnectionFailed:
            return (.sslFailure, "Chứng chỉ SSL/TLS không hợp lệ hoặc kết nối bảo mật thất bại.")
        case NSURLErrorBadServerResponse:
            return (.serverFailure, "Máy chủ đích phản hồi không hợp lệ.")
        default:
            return (.connectionFailure, error.localizedDescription)
        }
    }

    func configureEncryptedDNS(dohURL: String) {
        guard let url = URL(string: dohURL) else { return }
        NWParameters.PrivacyContext.default.requireEncryptedNameResolution(
            true,
            fallbackResolver: .https(url, serverAddresses: [])
        )
    }
}
