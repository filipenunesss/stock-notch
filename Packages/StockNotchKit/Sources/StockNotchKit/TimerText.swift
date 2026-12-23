import Foundation

/// Text input and display for the Timer tab.
public enum TimerText {
    /// Reads "25" as minutes, "1:30" as m:ss and "1:00:00" as h:mm:ss. Empty parts count as zero.
    public static func parse(_ text: String) -> Int? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map { part -> Int? in
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? 0 : Int(trimmed).flatMap { $0 >= 0 ? $0 : nil }
        }
        guard !parts.isEmpty, parts.count <= 3, !parts.contains(nil) else { return nil }
        let values = parts.compactMap { $0 }
        switch values.count {
        case 1: return values[0] * 60
        case 2: return values[0] * 60 + values[1]
        default: return values[0] * 3600 + values[1] * 60 + values[2]
        }
    }

    /// "5:00" under an hour, "1:05:09" from an hour up.
    public static func format(_ seconds: Int) -> String {
        let h = seconds / 3600, m = seconds % 3600 / 60, s = seconds % 60
        func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        return h > 0 ? "\(h):\(two(m)):\(two(s))" : "\(m):\(two(s))"
    }
}
