/// Decides how many of today's events the calendar widget can show, like the iPhone widget does.
public enum EventListLayout {
    public struct Metrics: Sendable {
        public var pill: Double, row: Double, footer: Double, spacing: Double
        public init(pill: Double, row: Double, footer: Double, spacing: Double) {
            self.pill = pill; self.row = row; self.footer = footer; self.spacing = spacing
        }
    }

    public struct Plan: Equatable, Sendable {
        /// Indexes of the events to show, in order.
        public var shown: [Int]
        /// Timed events drop to one line each when space is tight.
        public var compact: Bool
        /// How many events did not fit, and whether all of them are all-day.
        public var hiddenCount: Int
        public var hiddenAreAllDay: Bool
    }

    /// `allDay[i]` tells whether event `i` is all-day.
    public static func plan(allDay: [Bool], height: Double, metrics m: Metrics) -> Plan {
        let all = Array(allDay.indices)
        let full = allDay.reduce(0) { $0 + ($1 ? m.pill : m.row) + m.spacing } - m.spacing
        if full <= height { return Plan(shown: all, compact: false, hiddenCount: 0, hiddenAreAllDay: false) }

        let line = m.pill + m.spacing
        if Double(allDay.count) * line - m.spacing <= height { return Plan(shown: all, compact: true, hiddenCount: 0, hiddenAreAllDay: false) }

        var shown: [Int] = []
        var used = m.footer
        for i in all where used + line <= height {
            shown.append(i)
            used += line
        }
        let hidden = all.filter { !shown.contains($0) }
        return Plan(shown: shown, compact: true, hiddenCount: hidden.count, hiddenAreAllDay: hidden.allSatisfy { allDay[$0] })
    }
}
