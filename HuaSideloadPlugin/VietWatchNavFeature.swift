import SwiftUI

/// Plugs VietWatchNav directly into HuaSideload via its official `HuaSideloadPrivateFeatures` hook.
/// Gives the user ONE combined iPhone app with:
///  - HuaSideload's encrypted BLE pairing + .bin installer + Wear Engine P2P (0x34) channel
///  - VietWatchNav's live traffic smart routing + heading-up Vector Mini-Map streaming straight to Watch GT 4
@objc(HuaSideloadPrivateFeatures)
final class VietWatchNavPrivateFeatures: NSObject, WatchFeatureProvider {
    @MainActor func makeFeatures() -> [WatchFeature] {
        [VietWatchNavFeature()]
    }
}

@MainActor
final class VietWatchNavFeature: NSObject, WatchFeature, ObservableObject {
    static let watchBundleID = "com.vietwatchnav.watch"

    private weak var host: WatchFeatureHost?
    private let navViewModel = NavigationViewModel()
    @Published private var sentPackets: Int = 0
    @Published private var lastStatus: String = "Chưa mở VietWatchNav"
    @Published private var isPresentingNav: Bool = false

    var watchPackages: [String] { [Self.watchBundleID] }

    func attach(to host: WatchFeatureHost) {
        self.host = host
        navViewModel.onLiveBLEPacket = { [weak self] packet in
            self?.sendPacket(packet)
        }
        navViewModel.onLiveBLEStop = { [weak self] in
            self?.sendPacket(NavPacket.stop())
        }
        updateBLEState()
    }

    func watchPaired() {
        updateBLEState()
        host?.log(.info, "VietWatchNav: GT 4 đã kết nối BLE — sẵn sàng gửi Mini-Map.")
    }

    func connectionLost() {
        updateBLEState()
    }

    func handle(_ message: [String: Any], from package: String) async -> Bool {
        guard package == Self.watchBundleID else { return false }
        let type = message["t"] as? String ?? ""
        guard type == "ping" else { return false }

        host?.log(.info, "VietWatchNav: GT 4 gửi ping")
        if let latest = navViewModel.lastNavPacket, navViewModel.screenMode == .navigating {
            sendPacket(latest)
        } else {
            host?.bridge(for: package)?.send(["t": "pong"])
            lastStatus = "GT 4 đã kết nối app Mini-Map!"
        }
        updateBLEState()
        return true
    }

    func sections() -> AnyView {
        AnyView(VietWatchNavSectionView(feature: self))
    }

    // MARK: - BLE P2P Packet Sending (guaranteed < 950 bytes for Huawei LiteOS)

    fileprivate var isWatchPaired: Bool { host?.isPaired ?? false }
    fileprivate var hasWatchAppLoaded: Bool { host?.bridge(for: Self.watchBundleID) != nil }
    fileprivate var runtimeBundleID: String { Bundle.main.bundleIdentifier ?? "unknown" }

    fileprivate func openNavigation() {
        updateBLEState()
        isPresentingNav = true
    }

    fileprivate func sendSampleMiniMap() {
        guard let bridge = host?.bridge(for: Self.watchBundleID) else {
            lastStatus = "Chưa có VietWatchNav.bin trong mục Install!"
            return
        }
        let sample = NavPacket(
            t: "nav",
            st: NavStatus.navigating.rawValue,
            ic: ManeuverType.right.rawValue,
            d: 140,
            rd: "Le Thanh Ton",
            td: 1200,
            eta: "18:25",
            spd: 35,
            vib: 1,
            pts: [120, 220, 120, 176, 120, 118, 126, 102, 148, 96, 198, 96],
            tn: [124, 104]
        )
        sendDict(from: sample, via: bridge)
        lastStatus = "Đã gửi Mini-Map mẫu lên GT 4!"
    }

    private func sendPacket(_ packet: NavPacket) {
        updateBLEState()
        guard let bridge = host?.bridge(for: Self.watchBundleID) else { return }
        sendDict(from: packet, via: bridge)
    }

    private func sendDict(from packet: NavPacket, via bridge: WatchAppBridge) {
        var safePacket = packet
        var dict = encodeToDict(safePacket)

        // Ensure JSON stays safely below Wear Engine's 1 KB ceiling by trimming trailing points if needed
        if let raw = try? JSONSerialization.data(withJSONObject: dict), raw.count > 920,
           var pts = safePacket.pts, pts.count > 8 {
            while pts.count > 8 {
                pts.removeLast(2)
                safePacket = NavPacket(
                    t: safePacket.t,
                    st: safePacket.st,
                    ic: safePacket.ic,
                    d: safePacket.d,
                    rd: safePacket.rd,
                    td: safePacket.td,
                    eta: safePacket.eta,
                    spd: safePacket.spd,
                    vib: safePacket.vib,
                    pts: pts,
                    tn: safePacket.tn
                )
                dict = encodeToDict(safePacket)
                if let check = try? JSONSerialization.data(withJSONObject: dict), check.count <= 920 {
                    break
                }
            }
        }

        bridge.send(dict)
        sentPackets += 1
        lastStatus = "Đã gửi gói #\(sentPackets)"
    }

    private func encodeToDict(_ packet: NavPacket) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(packet),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return ["t": packet.t, "st": packet.st]
        }
        return dict
    }

    private func updateBLEState() {
        let paired = host?.isPaired ?? false
        let appReady = host?.bridge(for: Self.watchBundleID) != nil
        navViewModel.bleWatchConnected = paired && appReady
        if !paired {
            navViewModel.bleWatchStatusText = "BLE: Chưa kết nối GT 4"
        } else if !appReady {
            navViewModel.bleWatchStatusText = "BLE: Chưa nạp VietWatchNav.bin"
        } else {
            navViewModel.bleWatchStatusText = "BLE P2P: Đã sẵn sàng Mini-Map (\(sentPackets) gói)"
        }
    }

    fileprivate var navigationViewModel: NavigationViewModel { navViewModel }
    fileprivate var packetCount: Int { sentPackets }
    fileprivate var statusText: String { lastStatus }
    fileprivate var presentingNavBinding: Binding<Bool> {
        Binding(
            get: { self.isPresentingNav },
            set: { self.isPresentingNav = $0 }
        )
    }
}

private struct VietWatchNavSectionView: View {
    @ObservedObject var feature: VietWatchNavFeature

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "map.fill")
                        .foregroundColor(Color(red: 0.06, green: 0.78, blue: 0.49))
                    Text("VietWatchNav — Mini-Map GT 4")
                        .font(.headline)
                }

                Text(feature.statusText)
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack(spacing: 10) {
                    statusPill(ok: feature.isWatchPaired, label: feature.isWatchPaired ? "BLE đã nối" : "Chưa nối BLE")
                    statusPill(ok: feature.hasWatchAppLoaded, label: feature.hasWatchAppLoaded ? "Đã nạp .bin" : "Chưa có .bin")
                }

                Button {
                    feature.openNavigation()
                } label: {
                    HStack {
                        Image(systemName: "location.north.fill")
                        Text("Mở Bản Đồ & Dẫn Đường")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color(red: 0.06, green: 0.78, blue: 0.49))
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    feature.sendSampleMiniMap()
                } label: {
                    HStack {
                        Image(systemName: "applewatch.radiowaves.left.and.right")
                        Text("Gửi Mini-Map mẫu lên GT 4 (\(feature.packetCount) gói)")
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)

                Text("Bundle ID app: \(feature.runtimeBundleID)")
                    .font(.caption2.monospaced())
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }
            .padding(.vertical, 4)
        } header: {
            Text("VietWatchNav")
        } footer: {
            Text("Cài file VietWatchNav.bin qua tab Install → Install from Files (.bin)… rồi mở VietWatchNav trên GT 4 để nhận Mini-Map trực tiếp.")
        }
        .fullScreenCover(isPresented: feature.presentingNavBinding) {
            ZStack(alignment: .topLeading) {
                VietWatchNavHomeView(viewModel: feature.navigationViewModel)
                    .preferredColorScheme(.dark)

                Button {
                    feature.presentingNavBinding.wrappedValue = false
                } label: {
                    Image(systemName: "chevron.down.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.white.opacity(0.85))
                        .background(Color.black.opacity(0.45).clipShape(Circle()))
                }
                .padding(.top, 58)
                .padding(.leading, 14)
            }
        }
    }

    private func statusPill(ok: Bool, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(ok ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.secondary.opacity(0.15))
        .clipShape(Capsule())
    }
}
