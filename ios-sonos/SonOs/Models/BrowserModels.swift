import Foundation
import SwiftUI

enum SearchEngineOption: String, Codable, CaseIterable, Identifiable {
    case google = "Google"
    case duckduckgo = "DuckDuckGo"
    case bing = "Bing"
    case brave = "Brave Search"

    var id: String { rawValue }

    func searchURL(for query: String) -> URL? {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        switch self {
        case .google:
            return URL(string: "https://www.google.com/search?q=\(encoded)")
        case .duckduckgo:
            return URL(string: "https://duckduckgo.com/?q=\(encoded)")
        case .bing:
            return URL(string: "https://www.bing.com/search?q=\(encoded)")
        case .brave:
            return URL(string: "https://search.brave.com/search?q=\(encoded)")
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system = "Hệ thống"
    case light = "Sáng"
    case dark = "Tối"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum ToolbarPosition: String, Codable, CaseIterable, Identifiable {
    case bottom = "Phía dưới (Safari)"
    case top = "Phía trên"
    var id: String { rawValue }
}

enum SpeedOptimizationLevel: String, Codable, CaseIterable, Identifiable {
    case balanced = "Cân bằng (Giữ nguyên nét)"
    case highSpeed = "Tốc độ cao (Preload + HTTP/3)"
    case dataSaver = "Tiết kiệm nền (Không giảm ảnh)"
    var id: String { rawValue }
}

enum SmartAppPreference: String, Codable {
    case ask = "ask"
    case alwaysApp = "always_app"
    case alwaysSonOs = "always_sonos"
}

struct SmartAppRule: Codable, Identifiable, Equatable {
    var id: String
    var appName: String
    var domains: [String]
    var urlScheme: String
    var preference: SmartAppPreference
}

struct BrowserTab: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var urlString: String
    var isPrivate: Bool
    var isReaderMode: Bool
    var hideDistractions: Bool
    var desktopMode: Bool
    var fontScale: Double
    var blockedCount: Int
    var lastUpdated: Date

    init(
        id: UUID = UUID(),
        title: String = "Trang chủ",
        urlString: String = "",
        isPrivate: Bool = false
    ) {
        self.id = id
        self.title = title
        self.urlString = urlString
        self.isPrivate = isPrivate
        self.isReaderMode = false
        self.hideDistractions = false
        self.desktopMode = false
        self.fontScale = 1.0
        self.blockedCount = 0
        self.lastUpdated = Date()
    }
}

struct BookmarkItem: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var urlString: String
    var createdAt: Date
}

struct HistoryEntry: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var urlString: String
    var visitedAt: Date
}

struct DownloadRecord: Codable, Identifiable, Equatable {
    let id: UUID
    var fileName: String
    var sourceURL: String
    var bytesReceived: Int64
    var totalBytes: Int64
    var status: String
    var localPath: String?
    var createdAt: Date
}

struct SonOsSettings: Codable {
    // 1. General
    var restoreTabsOnLaunch: Bool = true
    var openNewTabsInBackground: Bool = false

    // 2. Appearance
    var appearance: AppearanceMode = .system
    var toolbarPosition: ToolbarPosition = .bottom

    // 3. Search Engine
    var searchEngine: SearchEngineOption = .google

    // 4. Privacy & Security
    var httpsFirst: Bool = true
    var blockAutoRedirects: Bool = true
    var blockPopups: Bool = true
    var phishingProtection: Bool = true
    var isolateSiteData: Bool = true
    var trustedRedirectDomains: [String] = []

    // 5. AdBlock Pro
    var adBlockEnabled: Bool = true
    var blockTrackers: Bool = true
    var adBlockExceptions: [String] = []
    var filterListLastUpdated: Date = Date()

    // 6. VPN & IP
    var vpnAutoReconnect: Bool = true
    var dnsLeakProtection: Bool = true
    var selectedVPNCountry: String = "Singapore"

    // 7. Smart App Link
    var smartAppLinkEnabled: Bool = true
    var smartAppRules: [SmartAppRule] = [
        SmartAppRule(id: "youtube", appName: "YouTube", domains: ["youtube.com", "youtu.be", "m.youtube.com"], urlScheme: "youtube://", preference: .ask),
        SmartAppRule(id: "facebook", appName: "Facebook", domains: ["facebook.com", "fb.watch", "m.facebook.com"], urlScheme: "fb://", preference: .ask),
        SmartAppRule(id: "tiktok", appName: "TikTok", domains: ["tiktok.com", "vm.tiktok.com"], urlScheme: "tiktok://", preference: .ask),
        SmartAppRule(id: "gmaps", appName: "Google Maps", domains: ["maps.google.com", "goo.gl/maps"], urlScheme: "comgooglemaps://", preference: .ask)
    ]

    // 8. Download Manager
    var askBeforeDownload: Bool = false

    // 9. Network & Speed
    var speedLevel: SpeedOptimizationLevel = .highSpeed
    var customDNSServer: String = "https://cloudflare-dns.com/dns-query"
    var preserveOriginalMediaQuality: Bool = true

    // 10. Default Applications
    var defaultBrowserPromptDismissed: Bool = false
}
