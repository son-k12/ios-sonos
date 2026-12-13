import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @EnvironmentObject var vpnManager: SonOsVPNManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("1. General") {
                    Toggle("Khôi phục tab khi mở lại", isOn: $store.settings.restoreTabsOnLaunch)
                    Toggle("Mở tab mới ở nền", isOn: $store.settings.openNewTabsInBackground)
                }
                Section("2. Appearance") {
                    Picker("Giao diện", selection: $store.settings.appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    Picker("Vị trí thanh địa chỉ", selection: $store.settings.toolbarPosition) {
                        ForEach(ToolbarPosition.allCases) { pos in
                            Text(pos.rawValue).tag(pos)
                        }
                    }
                }
                Section("3. Search Engine") {
                    Picker("Tìm kiếm mặc định", selection: $store.settings.searchEngine) {
                        ForEach(SearchEngineOption.allCases) { engine in
                            Text(engine.rawValue).tag(engine)
                        }
                    }
                }
                Section("4. Privacy & Security") {
                    Toggle("HTTPS-First", isOn: $store.settings.httpsFirst)
                    Toggle("Chống tự động chuyển hướng", isOn: $store.settings.blockAutoRedirects)
                    Toggle("Chặn popup tự mở", isOn: $store.settings.blockPopups)
                    Toggle("Chống phishing & mã độc", isOn: $store.settings.phishingProtection)
                    Toggle("Cô lập dữ liệu giữa website", isOn: $store.settings.isolateSiteData)
                }
                Section("5. AdBlock Pro") {
                    Toggle("Bật AdBlock Pro", isOn: $store.settings.adBlockEnabled)
                    Toggle("Chặn tracker theo dõi", isOn: $store.settings.blockTrackers)
                }
                Section("6. VPN & IP") {
                    LabeledContent("Trạng thái VPN", value: vpnManager.statusLabel)
                    LabeledContent("IP hiện tại", value: vpnManager.currentIPInfo?.ip ?? "Đang kiểm tra")
                    LabeledContent("Quốc gia", value: vpnManager.currentIPInfo?.country_name ?? "—")
                    Toggle("Tự động kết nối lại", isOn: $store.settings.vpnAutoReconnect)
                    Toggle("Chống rò rỉ DNS & IP", isOn: $store.settings.dnsLeakProtection)
                    Button("Kết nối VPN hệ thống") {
                        vpnManager.connectConfiguredVPN()
                    }
                }
                Section("7. Smart App Link") {
                    Toggle("Tự động nhận diện liên kết", isOn: $store.settings.smartAppLinkEnabled)
                    ForEach(store.settings.smartAppRules) { rule in
                        LabeledContent(rule.appName, value: rule.preference.rawValue)
                    }
                }
                Section("8. Download Manager") {
                    Toggle("Hỏi trước khi tải xuống", isOn: $store.settings.askBeforeDownload)
                    LabeledContent("Tệp đã lưu", value: "\(store.downloads.count)")
                }
                Section("9. Network & Speed") {
                    Picker("Mức tối ưu hóa", selection: $store.settings.speedLevel) {
                        ForEach(SpeedOptimizationLevel.allCases) { lvl in
                            Text(lvl.rawValue).tag(lvl)
                        }
                    }
                    TextField("Custom DNS-over-HTTPS", text: $store.settings.customDNSServer)
                    Toggle("Giữ nguyên chất lượng ảnh & video gốc", isOn: $store.settings.preserveOriginalMediaQuality)
                }
                Section("10. Default Applications") {
                    Button("Mở Cài đặt iOS để đặt SonOs làm mặc định") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
                Section("11. Data Management") {
                    Button("Xóa toàn bộ lịch sử, cookie & bộ nhớ đệm", role: .destructive) {
                        store.clearAllBrowsingData()
                    }
                }
                Section("12. About SonOs") {
                    LabeledContent("Sản phẩm", value: "SonOs Browser")
                    LabeledContent("Package ID", value: "Os.Son.trinhduyetweb.0.0.1")
                    LabeledContent("Phiên bản", value: "0.0.1")
                }
            }
            .navigationTitle("Cài đặt SonOs")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Lưu") {
                        store.saveAll()
                        dismiss()
                    }
                }
            }
        }
    }
}
