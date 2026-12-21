import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: NavigationViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Chọn đường thông minh & Kẹt xe") {
                    Picker("Chế độ tìm đường", selection: $viewModel.routingEngine) {
                        ForEach(RoutingEnginePreference.allCases) { engine in
                            Text(engine.displayName).tag(engine)
                        }
                    }

                    Toggle("Hiển thị kẹt xe trực tiếp trên bản đồ", isOn: $viewModel.showLiveTraffic)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("TomTom API Key (tùy chọn, miễn phí 20.000 lượt/tháng)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        TextField("Dán TomTom API key nếu muốn kẹt xe riêng cho xe máy", text: $viewModel.tomtomApiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.footnote.monospaced())
                        Text("Không cần nhập key vẫn dùng tốt Apple Traffic + Valhalla miễn phí 100%. Nếu muốn biết kẹt chính xác từng phút cho xe máy, đăng ký key miễn phí (không cần thẻ) tại developer.tomtom.com.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)

                    Toggle("Đọc chỉ đường tiếng Việt", isOn: $viewModel.voiceEnabled)
                }

                Section("Đồng bộ Huawei Watch GT 4") {
                    Toggle("Gửi mũi tên sang đồng hồ", isOn: $viewModel.watchSyncEnabled)
                    Toggle("Bỏ dấu tiếng Việt trên đồng hồ", isOn: $viewModel.stripDiacritics)
                    Toggle("Hiện khung GT 4 Mini-Map trên iPhone", isOn: $viewModel.showWatchPreview)

                    Button {
                        viewModel.requestNotificationPermissionAndTest()
                    } label: {
                        HStack {
                            Image(systemName: "bell.badge.fill")
                                .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                            Text("Gửi thử thông báo lên GT 4 (sau 3 giây)")
                                .fontWeight(.semibold)
                        }
                    }

                    HStack {
                        Text("Kênh truyền hiện tại")
                        Spacer()
                        Text(viewModel.bleWatchStatusText ?? "ANCS (Bản độc lập)")
                            .foregroundColor(viewModel.bleWatchConnected ? .green : .secondary)
                    }
                    HStack {
                        Text("Quyền thông báo iOS")
                        Spacer()
                        Text(viewModel.notificationsAuthorized ? "Đã bật" : "Chưa bật")
                            .foregroundColor(viewModel.notificationsAuthorized ? .green : .orange)
                    }
                }

                Section("Hướng dẫn bật nhận trên GT 4 (3 bước)") {
                    VStack(alignment: .leading, spacing: 8) {
                        guideRow("1", "Mở app Huawei Health trên iPhone → Thiết bị → Watch GT 4 → Thông báo.")
                        guideRow("2", "Bật công tắc Thông báo cho ứng dụng VietWatchNav.")
                        guideRow("3", "Tắt mục \"Tắt tiếng khi dùng điện thoại\" nếu muốn rung cả khi mở sáng màn hình iPhone. Khi chạy xe nên khóa màn hình iPhone bỏ túi.")
                    }
                    .padding(.vertical, 4)
                }

                Section("Thông tin phiên bản") {
                    HStack {
                        Text("Ứng dụng")
                        Spacer()
                        Text("VietWatchNav v1.1 (Free)")
                            .foregroundColor(.secondary)
                    }
                    Text("Hỗ trợ chọn đường thông minh né kẹt xe (Apple Live Traffic + Valhalla Xe máy + TomTom tùy chọn), tự rà soát tuyến nhanh hơn mỗi 3 phút, và gói dữ liệu Mini-Map Vector cho Watch GT 4.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        viewModel.isSettingsSheetPresented = false
                    }
                }
            }
        }
    }

    private func guideRow(_ num: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(num)
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(Color(red: 0.06, green: 0.78, blue: 0.49))
                .foregroundColor(.black)
                .clipShape(Circle())
            Text(text)
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }
}
