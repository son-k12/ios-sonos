import Foundation
import Network
import NetworkExtension

struct PublicIPInfo: Codable, Equatable {
    let ip: String
    let country_name: String?
    let city: String?
    let org: String?
}

@MainActor
final class SonOsVPNManager: ObservableObject {
    @Published var status: NEVPNStatus = .disconnected
    @Published var currentIPInfo: PublicIPInfo?
    @Published var isCheckingIP: Bool = false
    @Published var errorMessage: String?

    private var manager: NEVPNManager = .shared()
    private let pathMonitor = NWPathMonitor()

    var statusLabel: String {
        switch status {
        case .connected: return "Đã kết nối"
        case .connecting: return "Đang kết nối"
        case .reasserting: return "Đang kết nối lại"
        case .disconnecting: return "Đang ngắt kết nối"
        case .disconnected, .invalid: return "Chưa kết nối"
        @unknown default: return "Không xác định"
        }
    }

    init() {
        NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.status = self?.manager.connection.status ?? .disconnected
                await self?.refreshRealPublicIP()
            }
        }
        loadVPNProfile()
        startNetworkMonitor()
    }

    func loadVPNProfile() {
        manager.loadFromPreferences { [weak self] error in
            Task { @MainActor in
                if let error {
                    self?.errorMessage = "Chưa cấu hình VPN hệ thống: \(error.localizedDescription)"
                }
                self?.status = self?.manager.connection.status ?? .disconnected
                await self?.refreshRealPublicIP()
            }
        }
    }

    func connectConfiguredVPN() {
        errorMessage = nil
        manager.loadFromPreferences { [weak self] error in
            guard let self else { return }
            if let error {
                Task { @MainActor in
                    self.errorMessage = "Không thể tải cấu hình VPN: \(error.localizedDescription)"
                }
                return
            }
            guard self.manager.protocolConfiguration != nil else {
                Task { @MainActor in
                    self.errorMessage = "Cần nạp hồ sơ WireGuard/IKEv2 thực tế (NETunnelProviderManager) trước khi kết nối. SonOs không mô phỏng VPN giả."
                }
                return
            }
            do {
                try self.manager.connection.startVPNTunnel()
            } catch {
                Task { @MainActor in
                    self.errorMessage = "Kết nối VPN thất bại: \(error.localizedDescription)"
                }
            }
        }
    }

    func disconnectVPN() {
        manager.connection.stopVPNTunnel()
    }

    func refreshRealPublicIP() async {
        isCheckingIP = true
        defer { isCheckingIP = false }
        guard let url = URL(string: "https://ipapi.co/json/") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(PublicIPInfo.self, from: data)
            self.currentIPInfo = decoded
        } catch {
            self.errorMessage = "Không thể xác minh IP công cộng: \(error.localizedDescription)"
        }
    }

    private func startNetworkMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            if path.status == .satisfied {
                Task { @MainActor in
                    await self?.refreshRealPublicIP()
                }
            }
        }
        pathMonitor.start(queue: DispatchQueue.global(qos: .utility))
    }
}
