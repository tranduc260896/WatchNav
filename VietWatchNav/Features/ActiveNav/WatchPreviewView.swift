import SwiftUI

/// Live circular preview mimicking Huawei Watch GT 4 AMOLED (466x466) with a real heading-up Vector Mini-Map.
struct WatchPreviewView: View {
    let progress: NavProgress
    let miniMap: MiniMapSnapshot?
    let lastMessage: WatchAlertMessage?
    let onDismiss: () -> Void

    private let bezelSize: CGFloat = 172

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ZStack {
                // AMOLED black circular watch screen
                Circle()
                    .fill(Color.black)

                // Heading-up Vector Mini-Map Canvas (exact same 240x240 coordinates sent to WatchApp)
                if let snap = miniMap {
                    MiniMapCanvasView(snapshot: snap)
                        .frame(width: bezelSize, height: bezelSize)
                        .clipShape(Circle())
                }

                // Top & bottom subtle gradient scrims so text stays ultra-readable over the mini-map
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.92), Color.black.opacity(0.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 62)

                    Spacer()

                    LinearGradient(
                        colors: [Color.black.opacity(0.0), Color.black.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 52)
                }
                .clipShape(Circle())

                // Crisp maneuver HUD overlaid on the watch mini-map
                VStack {
                    VStack(spacing: 1) {
                        Text("GT 4 MINI-MAP")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62).opacity(0.9))

                        HStack(spacing: 5) {
                            Text(progress.displayManeuver.watchSymbol)
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundColor(.white)
                            Text(NavFormatters.distance(progress.distanceToNextTurnMeters))
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(Color(red: 0.20, green: 0.88, blue: 0.62))
                                .monospacedDigit()
                        }
                    }
                    .padding(.top, 12)

                    Spacer()

                    VStack(spacing: 1) {
                        Text(NavFormatters.truncate(progress.displayStreet, maxLength: 18))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(NavFormatters.etaString(progress.eta))
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.gray)
                            .monospacedDigit()
                    }
                    .padding(.bottom, 12)
                }
                .padding(.horizontal, 18)

                // Metallic GT 4 bezel ring
                Circle()
                    .stroke(Color(red: 0.06, green: 0.78, blue: 0.49), lineWidth: 3)
            }
            .frame(width: bezelSize, height: bezelSize)
            .shadow(color: .black.opacity(0.65), radius: 12, x: 0, y: 4)

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 21))
                    .foregroundColor(.white.opacity(0.85))
                    .background(Color.black.clipShape(Circle()))
            }
            .offset(x: 4, y: -4)
        }
    }
}

private struct MiniMapCanvasView: View {
    let snapshot: MiniMapSnapshot

    var body: some View {
        Canvas { context, size in
            let scaleX = size.width / CGFloat(max(1, snapshot.size))
            let scaleY = size.height / CGFloat(max(1, snapshot.size))
            let uPt = CGPoint(
                x: CGFloat(snapshot.userPoint.x) * scaleX,
                y: CGFloat(snapshot.userPoint.y) * scaleY
            )

            // Subtle radar range rings
            for radius in [size.width * 0.22, size.width * 0.38] {
                let ringRect = CGRect(
                    x: uPt.x - radius,
                    y: uPt.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                context.stroke(
                    Path(ellipseIn: ringRect),
                    with: .color(Color.white.opacity(0.08)),
                    lineWidth: 1
                )
            }

            // Vector route polyline (glow + core)
            if snapshot.points.count >= 2 {
                var path = Path()
                for (i, pt) in snapshot.points.enumerated() {
                    let p = CGPoint(x: CGFloat(pt.x) * scaleX, y: CGFloat(pt.y) * scaleY)
                    if i == 0 {
                        path.move(to: p)
                    } else {
                        path.addLine(to: p)
                    }
                }

                context.stroke(
                    path,
                    with: .color(Color(red: 0.06, green: 0.78, blue: 0.49).opacity(0.30)),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round)
                )
                context.stroke(
                    path,
                    with: .color(Color(red: 0.16, green: 0.90, blue: 0.62)),
                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
                )
            }

            // Next turn waypoint dot (amber)
            if let turn = snapshot.nextTurnPoint {
                let tp = CGPoint(x: CGFloat(turn.x) * scaleX, y: CGFloat(turn.y) * scaleY)
                let dotRect = CGRect(x: tp.x - 5, y: tp.y - 5, width: 10, height: 10)
                context.fill(Path(ellipseIn: dotRect), with: .color(Color.yellow))
                context.stroke(Path(ellipseIn: dotRect), with: .color(Color.black), lineWidth: 1.5)
            }

            // Heading-up user navigation chevron
            var chevron = Path()
            chevron.move(to: CGPoint(x: uPt.x, y: uPt.y - 9))
            chevron.addLine(to: CGPoint(x: uPt.x - 7, y: uPt.y + 7))
            chevron.addLine(to: CGPoint(x: uPt.x, y: uPt.y + 3))
            chevron.addLine(to: CGPoint(x: uPt.x + 7, y: uPt.y + 7))
            chevron.closeSubpath()
            context.fill(chevron, with: .color(.white))
            context.stroke(chevron, with: .color(Color.black.opacity(0.7)), lineWidth: 1.2)
        }
    }
}
