import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: NavigationViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Đồng bộ Huawei Watch GT 4") {
                    Toggle("Gửi mũi tên sang đồng hồ", isOn: $viewModel.watchSyncEnabled)
                    Toggle("Bỏ dấu tiếng Việt trên đồng hồ", isOn: $viewModel.stripDiacritics)
                    Toggle("Hiện khung xem trước GT 4", isOn: $viewModel.showWatchPreview)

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
                        Text("ANCS (Giai đoạn 1)")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Quyền thông báo iOS")
                        Spacer()
                        Text(viewModel.notificationsAuthorized ? "Đã bật" : "Chưa bật")
                            .foregroundColor(viewModel.notificationsAuthorized ? .green : .orange)
                    }
                }

                Section("Định tuyến & Giọng nói") {
                    Picker("Nguồn tìm đường", selection: $viewModel.routingEngine) {
                        ForEach(RoutingEnginePreference.allCases) { engine in
                            Text(engine.displayName).tag(engine)
                        }
                    }

                    Toggle("Đọc chỉ đường tiếng Việt", isOn: $viewModel.voiceEnabled)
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
                        Text("VietWatchNav v1.0 (Free)")
                            .foregroundColor(.secondary)
                    }
                    Text("Giai đoạn 1 dùng Valhalla OSM (miễn phí, hỗ trợ xe máy) + Apple Maps dự phòng, đồng bộ mũi tên & mốc khoảng cách (500m, 250m, 120m, 50m, 20m) qua Huawei Health.")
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
