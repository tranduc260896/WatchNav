import SwiftUI

struct ManeuverBannerView: View {
    let progress: NavProgress
    let isSimulating: Bool

    private var bannerColor: Color {
        if progress.status == .rerouting || progress.isOffRoute {
            return Color(red: 0.85, green: 0.47, blue: 0.02)
        }
        return Color(red: 0.02, green: 0.52, blue: 0.36)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 68, height: 68)

                    Image(systemName: progress.status == .rerouting ? "arrow.triangle.2.circlepath" : progress.displayManeuver.sfSymbol)
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    if progress.status == .rerouting {
                        Text("Đang tìm lại đường...")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.white)
                        Text("Vui lòng đi chậm và chờ cập nhật")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.9))
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(NavFormatters.distance(progress.distanceToNextTurnMeters))
                                .font(.system(size: 34, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()

                            if isSimulating {
                                Text("DEMO")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.black.opacity(0.35))
                                    .foregroundColor(.yellow)
                                    .clipShape(Capsule())
                            }
                        }

                        Text(progress.displayStreet.isEmpty ? progress.displayTitle : progress.displayStreet)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)
            }

            if !progress.displayInstruction.isEmpty && progress.status == .navigating {
                Text(progress.displayInstruction)
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(1)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(bannerColor)
                .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 6)
        )
    }
}
