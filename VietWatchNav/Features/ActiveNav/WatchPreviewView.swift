import SwiftUI

/// Live circular preview mimicking what Huawei Watch GT 4 displays (466x466 AMOLED).
struct WatchPreviewView: View {
    let progress: NavProgress
    let lastMessage: WatchAlertMessage?
    let onDismiss: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ZStack {
                Circle()
                    .fill(Color.black)
                    .overlay(
                        Circle()
                            .stroke(Color(red: 0.06, green: 0.78, blue: 0.49), lineWidth: 3)
                    )
                    .shadow(color: .black.opacity(0.6), radius: 10, x: 0, y: 4)

                VStack(spacing: 4) {
                    Text("GT 4 PREVIEW")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62).opacity(0.85))

                    Text(progress.displayManeuver.watchSymbol)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)

                    Text(NavFormatters.distance(progress.distanceToNextTurnMeters))
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                        .monospacedDigit()

                    Text(NavFormatters.truncate(progress.displayStreet, maxLength: 18))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.92))
                        .lineLimit(1)

                    Text(NavFormatters.etaString(progress.eta))
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                }
                .padding(12)
            }
            .frame(width: 138, height: 138)

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.white.opacity(0.8))
                    .background(Color.black.clipShape(Circle()))
            }
            .offset(x: 4, y: -4)
        }
    }
}
