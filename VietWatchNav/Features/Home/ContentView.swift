import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: NavigationViewModel

    var body: some View {
        ZStack {
            // Full-screen MapKit view
            NavigationMapView(
                route: viewModel.activeRoute,
                screenMode: viewModel.screenMode,
                userCoordinate: viewModel.userCoordinate,
                simulatedCoordinate: viewModel.simulatedCoordinate,
                snappedCoordinate: viewModel.progress?.snappedCoordinate,
                heading: viewModel.cameraHeading,
                isFollowingUser: viewModel.isFollowingUser,
                recenterTrigger: viewModel.recenterTrigger,
                onUserPan: {
                    if viewModel.isFollowingUser {
                        viewModel.isFollowingUser = false
                    }
                },
                onLongPressCoordinate: { coord in
                    viewModel.selectMapCoordinate(coord)
                }
            )
            .ignoresSafeArea()

            // Foreground HUD overlay
            VStack(spacing: 10) {
                topOverlay

                if let banner = viewModel.statusBanner {
                    Text(banner)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.8))
                        .clipShape(Capsule())
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                // Floating Watch GT 4 preview & quick action buttons
                HStack(alignment: .bottom) {
                    if viewModel.screenMode == .navigating,
                       viewModel.showWatchPreview,
                       let progress = viewModel.progress {
                        WatchPreviewView(
                            progress: progress,
                            lastMessage: viewModel.lastWatchMessage,
                            onDismiss: { viewModel.showWatchPreview = false }
                        )
                        .transition(.scale.combined(with: .opacity))
                    }

                    Spacer()

                    floatingActionButtons
                }
                .padding(.horizontal, 14)

                bottomOverlay
            }
            .padding(.top, 8)
            .padding(.bottom, 10)

            // Loading route overlay
            if viewModel.isLoadingRoute {
                Color.black.opacity(0.35).ignoresSafeArea()
                VStack(spacing: 10) {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                    Text("Đang tính tuyến đường...")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                }
                .padding(22)
                .background(Color(red: 0.08, green: 0.12, blue: 0.18).opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: viewModel.screenMode)
        .animation(.easeInOut(duration: 0.22), value: viewModel.statusBanner)
        .sheet(isPresented: $viewModel.isSearchSheetPresented) {
            SearchSheetView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isSettingsSheetPresented) {
            SettingsView(viewModel: viewModel)
        }
        .alert("Thông báo", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - Top Overlay

    @ViewBuilder
    private var topOverlay: some View {
        switch viewModel.screenMode {
        case .idle, .routePreview:
            HStack(spacing: 10) {
                Button {
                    viewModel.isSearchSheetPresented = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                        Text(viewModel.selectedDestination?.title ?? "Tìm nơi muốn đến...")
                            .foregroundColor(viewModel.selectedDestination == nil ? .white.opacity(0.7) : .white)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .background(Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)
                }

                Button {
                    viewModel.isSettingsSheetPresented = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 19))
                        .foregroundColor(.white)
                        .frame(width: 48, height: 48)
                        .background(Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.94))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)
                }
            }
            .padding(.horizontal, 14)

        case .navigating:
            if let progress = viewModel.progress {
                ManeuverBannerView(progress: progress, isSimulating: viewModel.isSimulating)
                    .padding(.horizontal, 12)
            }

        case .arrived:
            EmptyView()
        }
    }

    // MARK: - Floating Right Buttons

    private var floatingActionButtons: some View {
        VStack(spacing: 10) {
            if viewModel.screenMode == .navigating {
                circleButton(icon: viewModel.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    viewModel.voiceEnabled.toggle()
                }
            }

            if viewModel.screenMode == .idle {
                circleButton(icon: "play.fill") {
                    viewModel.startQuickDemo()
                }
            }

            circleButton(icon: viewModel.isFollowingUser ? "location.fill" : "location") {
                viewModel.recenter()
            }
        }
    }

    private func circleButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 46, height: 46)
                .background(Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.92))
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.35), radius: 6, x: 0, y: 3)
        }
    }

    // MARK: - Bottom Overlay

    @ViewBuilder
    private var bottomOverlay: some View {
        switch viewModel.screenMode {
        case .idle:
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ForEach(VehicleProfile.allCases) { profile in
                        Button {
                            viewModel.vehicle = profile
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: profile.sfSymbol)
                                Text(profile.displayName)
                                    .font(.caption.weight(.bold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(viewModel.vehicle == profile ? Color(red: 0.06, green: 0.78, blue: 0.49) : Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.92))
                            .foregroundColor(viewModel.vehicle == profile ? .black : .white)
                            .clipShape(Capsule())
                        }
                    }
                    Spacer()
                }

                Text("Nhấn giữ lên bản đồ để ghim điểm đến • Chạm ▶ để chạy thử")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.65))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 14)

        case .routePreview:
            if let route = viewModel.activeRoute {
                routePreviewCard(route)
                    .padding(.horizontal, 12)
            }

        case .navigating:
            if let progress = viewModel.progress {
                BottomNavCardView(
                    progress: progress,
                    watchSyncEnabled: viewModel.watchSyncEnabled,
                    watchSentCount: viewModel.watchSentCount,
                    onStop: { viewModel.stopNavigation() },
                    onToggleWatchPreview: { viewModel.showWatchPreview.toggle() }
                )
                .padding(.horizontal, 12)
            }

        case .arrived:
            VStack(spacing: 14) {
                Image(systemName: "flag.checkered.circle.fill")
                    .font(.system(size: 46))
                    .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                Text("Bạn đã đến nơi!")
                    .font(.title2.bold())
                    .foregroundColor(.white)
                if let name = viewModel.selectedDestination?.title {
                    Text(name)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
                Button {
                    viewModel.clearRoute()
                } label: {
                    Text("Hoàn tất")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color(red: 0.20, green: 0.88, blue: 0.62))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(20)
            .background(Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 14)
        }
    }

    private func routePreviewCard(_ route: NavRoute) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(route.destinationName)
                        .font(.headline)
                        .foregroundColor(.white)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text(NavFormatters.duration(route.totalDurationSeconds))
                            .font(.title3.bold())
                            .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                        Text("(\(NavFormatters.distance(route.totalDistanceMeters)))")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.8))
                    }

                    Text("\(route.providerName) • \(route.vehicle.displayName) • \(route.steps.count) chặng")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button {
                    viewModel.clearRoute()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.gray)
                }
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.startNavigation(simulated: false)
                } label: {
                    HStack {
                        Image(systemName: "location.north.fill")
                        Text("Bắt đầu đi")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color(red: 0.06, green: 0.78, blue: 0.49))
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button {
                    viewModel.startNavigation(simulated: true)
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("Chạy thử")
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.12))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(red: 0.07, green: 0.10, blue: 0.16).opacity(0.96))
                .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: -4)
        )
    }
}
