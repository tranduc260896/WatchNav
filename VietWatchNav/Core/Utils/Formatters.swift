import Foundation

enum NavFormatters {
    private static let etaFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df
    }()

    /// Formats distance nicely for Vietnamese drivers (e.g. "20 m", "150 m", "1.4 km").
    static func distance(_ meters: Double) -> String {
        let clamped = max(0, meters)
        if clamped < 1000 {
            if clamped < 50 {
                let rounded = max(5, Int((clamped / 5.0).rounded()) * 5)
                return "\(rounded) m"
            } else {
                let rounded = Int((clamped / 10.0).rounded()) * 10
                return "\(rounded) m"
            }
        } else if clamped < 10_000 {
            return String(format: "%.1f km", clamped / 1000.0)
        } else {
            return String(format: "%.0f km", clamped / 1000.0)
        }
    }

    static func duration(_ seconds: Double) -> String {
        let mins = max(1, Int((seconds / 60.0).rounded()))
        if mins < 60 {
            return "\(mins) phút"
        }
        let hours = mins / 60
        let rem = mins % 60
        return rem == 0 ? "\(hours) giờ" : "\(hours)g \(rem)p"
    }

    static func etaString(_ date: Date) -> String {
        etaFormatter.string(from: date)
    }

    /// Removes Vietnamese diacritics if user enables ASCII-safe watch display.
    static func stripDiacritics(_ text: String) -> String {
        let replaced = text
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
        return replaced.folding(options: .diacriticInsensitive, locale: Locale(identifier: "vi_VN"))
    }

    static func truncate(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength, maxLength > 1 else { return text }
        let end = text.index(text.startIndex, offsetBy: maxLength - 1)
        return String(text[..<end]) + "…"
    }
}
