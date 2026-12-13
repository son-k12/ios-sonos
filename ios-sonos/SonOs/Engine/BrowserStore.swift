import Foundation
import SwiftUI
import WebKit

@MainActor
final class BrowserStore: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var tabs: [BrowserTab] = []
    @Published var activeTabID: UUID?
    @Published var bookmarks: [BookmarkItem] = []
    @Published var history: [HistoryEntry] = []
    @Published var downloads: [DownloadRecord] = []
    @Published var settings: SonOsSettings = SonOsSettings()

    @Published var pendingRedirectURL: URL?
    @Published var pendingSmartLink: (URL, SmartAppRule)?
    @Published var currentDownloadSpeedBytesPerSec: Double = 0
    @Published var totalSessionBytes: Int64 = 0

    private let settingsKey = "sonos.settings.v1"
    private let tabsKey = "sonos.tabs.v1"
    private let bookmarksKey = "sonos.bookmarks.v1"
    private let historyKey = "sonos.history.v1"
    private let downloadsKey = "sonos.downloads.v1"

    private lazy var downloadSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    var activeTab: BrowserTab? {
        tabs.first(where: { $0.id == activeTabID })
    }

    override init() {
        super.init()
        loadPersistedState()
    }

    func loadPersistedState() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? decoder.decode(SonOsSettings.self, from: data) {
            settings = decoded
        }
        if let data = UserDefaults.standard.data(forKey: bookmarksKey),
           let decoded = try? decoder.decode([BookmarkItem].self, from: data) {
            bookmarks = decoded
        } else {
            bookmarks = [
                BookmarkItem(id: UUID(), title: "Google", urlString: "https://www.google.com", createdAt: Date()),
                BookmarkItem(id: UUID(), title: "Wikipedia", urlString: "https://vi.wikipedia.org", createdAt: Date()),
                BookmarkItem(id: UUID(), title: "GitHub", urlString: "https://github.com", createdAt: Date())
            ]
        }
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let decoded = try? decoder.decode([HistoryEntry].self, from: data) {
            history = decoded
        }
        if let data = UserDefaults.standard.data(forKey: downloadsKey),
           let decoded = try? decoder.decode([DownloadRecord].self, from: data) {
            downloads = decoded
        }
    }

    func restoreSessionIfNeeded() {
        if settings.restoreTabsOnLaunch,
           let data = UserDefaults.standard.data(forKey: tabsKey),
           let decoded = try? JSONDecoder().decode([BrowserTab].self, from: data),
           !decoded.isEmpty {
            tabs = decoded.filter { !$0.isPrivate }
        }
        if tabs.isEmpty {
            let initial = BrowserTab(title: "Trang chủ", urlString: "", isPrivate: false)
            tabs = [initial]
        }
        activeTabID = tabs.first?.id
    }

    func saveAll() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
        let persistentTabs = tabs.filter { !$0.isPrivate }
        if let data = try? encoder.encode(persistentTabs) {
            UserDefaults.standard.set(data, forKey: tabsKey)
        }
        if let data = try? encoder.encode(bookmarks) {
            UserDefaults.standard.set(data, forKey: bookmarksKey)
        }
        if let data = try? encoder.encode(history) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
        if let data = try? encoder.encode(downloads) {
            UserDefaults.standard.set(data, forKey: downloadsKey)
        }
    }

    func openNewTab(isPrivate: Bool = false, urlString: String = "") {
        let newTab = BrowserTab(title: isPrivate ? "Tab ẩn danh" : "Trang chủ", urlString: urlString, isPrivate: isPrivate)
        tabs.append(newTab)
        activeTabID = newTab.id
        saveAll()
    }

    func closeTab(_ id: UUID) {
        tabs.removeAll(where: { $0.id == id })
        if tabs.isEmpty {
            openNewTab()
        } else if activeTabID == id {
            activeTabID = tabs.last?.id
        }
        saveAll()
    }

    func navigateActiveTab(input: String) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabID }) else { return }
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let resolvedURL: URL?
        if trimmed.contains(".") && !trimmed.contains(" ") {
            let raw = trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") ? trimmed : "https://\(trimmed)"
            if let parsed = URL(string: raw) {
                resolvedURL = SecurityCore.shared.upgradeToHTTPSIfNeeded(parsed, httpsFirst: settings.httpsFirst)
            } else {
                resolvedURL = settings.searchEngine.searchURL(for: trimmed)
            }
        } else {
            resolvedURL = settings.searchEngine.searchURL(for: trimmed)
        }

        if let finalURL = resolvedURL {
            tabs[idx].urlString = finalURL.absoluteString
            tabs[idx].lastUpdated = Date()
            if !tabs[idx].isPrivate {
                history.insert(HistoryEntry(id: UUID(), title: finalURL.host ?? finalURL.absoluteString, urlString: finalURL.absoluteString, visitedAt: Date()), at: 0)
            }
            saveAll()
        }
    }

    func updateSmartAppPreference(ruleID: String, preference: SmartAppPreference) {
        if let index = settings.smartAppRules.firstIndex(where: { $0.id == ruleID }) {
            settings.smartAppRules[index].preference = preference
            saveAll()
        }
    }

    func startDownload(url: URL) {
        let task = downloadSession.downloadTask(with: url)
        let record = DownloadRecord(
            id: UUID(),
            fileName: url.lastPathComponent.isEmpty ? "sonos-download" : url.lastPathComponent,
            sourceURL: url.absoluteString,
            bytesReceived: 0,
            totalBytes: 0,
            status: "Đang tải",
            localPath: nil,
            createdAt: Date()
        )
        downloads.insert(record, at: 0)
        task.taskDescription = record.id.uuidString
        task.resume()
        saveAll()
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        Task { @MainActor in
            self.totalSessionBytes += bytesWritten
            self.currentDownloadSpeedBytesPerSec = Double(bytesWritten) * 4.0
            if let idString = downloadTask.taskDescription,
               let id = UUID(uuidString: idString),
               let index = self.downloads.firstIndex(where: { $0.id == id }) {
                self.downloads[index].bytesReceived = totalBytesWritten
                self.downloads[index].totalBytes = totalBytesExpectedToWrite
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let fileName = downloadTask.response?.suggestedFilename ?? "file.bin"
        let destination = docs?.appendingPathComponent(fileName)
        if let destination {
            try? FileManager.default.removeItem(at: destination)
            try? FileManager.default.moveItem(at: location, to: destination)
        }
        Task { @MainActor in
            if let idString = downloadTask.taskDescription,
               let id = UUID(uuidString: idString),
               let index = self.downloads.firstIndex(where: { $0.id == id }) {
                self.downloads[index].status = "Hoàn tất"
                self.downloads[index].localPath = destination?.path
                self.saveAll()
            }
        }
    }

    func clearAllBrowsingData() {
        history.removeAll()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {}
        saveAll()
    }
}
