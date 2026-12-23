import Testing
@testable import StockNotchKit

@Suite struct TimerTextTests {
    @Test(arguments: [("25", 1500), ("1:30", 90), ("1:00:00", 3600), (":30", 30), ("0", 0)])
    func parses(_ input: String, _ seconds: Int) {
        #expect(TimerText.parse(input) == seconds)
    }

    @Test(arguments: ["abc", "1:2:3:4", "-5", "1:-2"])
    func rejects(_ input: String) {
        #expect(TimerText.parse(input) == nil)
    }

    @Test func formats() {
        #expect(TimerText.format(300) == "5:00")
        #expect(TimerText.format(59) == "0:59")
        #expect(TimerText.format(3909) == "1:05:09")
    }
}

@Suite struct EventListLayoutTests {
    let metrics = EventListLayout.Metrics(pill: 15, row: 26, footer: 12, spacing: 3)

    @Test func everythingFits() {
        let plan = EventListLayout.plan(allDay: [true, false], height: 100, metrics: metrics)
        #expect(plan == .init(shown: [0, 1], compact: false, hiddenCount: 0, hiddenAreAllDay: false))
    }

    @Test func compactsBeforeHiding() {
        // Full rows need 15+3+26+3+26 = 73, one line each needs 15+3+15+3+15 = 51.
        let plan = EventListLayout.plan(allDay: [true, false, false], height: 60, metrics: metrics)
        #expect(plan.shown == [0, 1, 2])
        #expect(plan.compact)
    }

    @Test func hidesTheRestWithFooter() {
        let plan = EventListLayout.plan(allDay: [false, false, true, true, true], height: 50, metrics: metrics)
        #expect(plan.shown == [0, 1])
        #expect(plan.hiddenCount == 3)
        #expect(plan.hiddenAreAllDay)
    }
}

@Suite struct SetupFlowTests {
    @Test func startsAtFirstUnanswered() {
        #expect(SetupFlow.start(granted: [true, true, false, false]) == 2)
        #expect(SetupFlow.start(granted: [false, true]) == 0)
    }

    @Test func allGrantedOpensOnSummary() {
        #expect(SetupFlow.start(granted: [true, true, true]) == 3)
        #expect(SetupFlow.start(granted: []) == 0)
    }

    @Test func skipsGrantedSteps() {
        #expect(SetupFlow.next(after: 0, granted: [false, true, true, false]) == 3)
    }

    @Test func endsOnSummary() {
        #expect(SetupFlow.next(after: 2, granted: [false, false, false]) == 3)
        #expect(SetupFlow.next(after: 1, granted: [false, false, true]) == 3)
    }
}
