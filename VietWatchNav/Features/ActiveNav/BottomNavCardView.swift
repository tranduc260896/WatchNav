import SwiftUI

struct BottomNavCardView: View {
    let progress: NavProgress
    let watchSyncEnabled: Bool
    let watchSentCount: Int
    let onStop: () -> Void
    let onToggleWatchPreview: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(NavFormatters.duration(progress.totalRemainingSeconds))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                        .monospacedDigit()

                    HStack(spacing: 6) {
                        Text(NavFormatters.distance(progress.totalRemainingMeters))
                        Text("•")
                        Text("Đến \(NavFormatters.etaString(progress.eta))")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white.opacity(0.82))
                    .monospacedDigit()
                }

                Spacer()

                // Speedometer pill
                VStack(spacing: 0) {
                    Text("\(Int(progress.speedKmh.rounded()))")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .monospacedDigit()
                    Text("km/h")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.65))
                }
                .frame(width: 58, height: 50)
                .background(Color.white.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button(action: onStop) {
                    Text("Thoát")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(Color.red.opacity(0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.leading, 8)
            }

            Divider().background(Color.white.opacity(0.15))

            Button(action: onToggleWatchPreview) {
                HStack(spacing: 8) {
                    Image(systemName: watchSyncEnabled ? "applewatch.radiowaves.left.and.right" : "applewatch.slash")
                        .foregroundColor(watchSyncEnabled ? Color(red: 0.20, green: 0.88, blue: 0.62) : .gray)
                    Text(watchSyncEnabled ? "GT 4: Đang đồng bộ (\(watchSentCount) lần gửi)" : "GT 4: Đã tắt đồng bộ")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text("Xem mặt đồng hồ")
                        .font(.caption2.bold())
                        .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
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
