//
//  SetupFlow.swift
//  StockNotchKit
//

/// Order of the permission setup: one step per permission, already granted ones are skipped,
/// and an index equal to the step count means the summary.
public enum SetupFlow {
    /// Where the setup opens: the first permission still unanswered, or the summary if none.
    public static func start(granted: [Bool]) -> Int {
        granted.firstIndex(of: false) ?? granted.count
    }

    /// The next unanswered permission after `index`, or the summary.
    public static func next(after index: Int, granted: [Bool]) -> Int {
        granted.indices.first { $0 > index && !granted[$0] } ?? granted.count
    }
}
