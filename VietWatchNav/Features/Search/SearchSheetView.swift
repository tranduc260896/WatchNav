import SwiftUI

struct SearchSheetView: View {
    @ObservedObject var viewModel: NavigationViewModel
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                // Search field
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    TextField("Tìm địa chỉ, quán ăn, tên đường...", text: $viewModel.searchQuery)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isSearchFocused)
                        .submitLabel(.search)

                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal)

                // Vehicle picker
                HStack(spacing: 8) {
                    ForEach(VehicleProfile.allCases) { profile in
                        Button {
                            viewModel.vehicle = profile
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: profile.sfSymbol)
                                Text(profile.displayName)
                                    .font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(viewModel.vehicle == profile ? Color(red: 0.06, green: 0.78, blue: 0.49) : Color.white.opacity(0.08))
                            .foregroundColor(viewModel.vehicle == profile ? .black : .white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal)

                // Results list
                List {
                    if viewModel.isSearching {
                        HStack {
                            ProgressView()
                            Text("Đang tìm kiếm...")
                                .foregroundColor(.secondary)
                        }
                    } else if !viewModel.searchResults.isEmpty {
                        Section("Kết quả tìm kiếm") {
                            ForEach(viewModel.searchResults) { place in
                                placeRow(place)
                            }
                        }
                    } else if !viewModel.searchQuery.isEmpty {
                        Text("Không tìm thấy địa điểm phù hợp.")
                            .foregroundColor(.secondary)
                    } else {
                        if !viewModel.recentPlaces.isEmpty {
                            Section("Gần đây") {
                                ForEach(viewModel.recentPlaces) { place in
                                    placeRow(place)
                                }
                            }
                        }

                        Section("Thử nhanh (không cần ra đường)") {
                            Button {
                                viewModel.isSearchSheetPresented = false
                                viewModel.startQuickDemo()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "play.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Chạy thử: Bến Thành → Đức Bà")
                                            .font(.body.weight(.semibold))
                                            .foregroundColor(.white)
                                        Text("Mô phỏng GPS để test mũi tên & rung GT 4")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("Đi đâu?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") {
                        viewModel.isSearchSheetPresented = false
                    }
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    isSearchFocused = true
                }
            }
        }
    }

    private func placeRow(_ place: SearchPlace) -> some View {
        Button {
            viewModel.selectPlace(place)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .font(.title2)
                    .foregroundColor(.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.title)
                        .font(.body.weight(.medium))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    if !place.subtitle.isEmpty {
                        Text(place.subtitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}
