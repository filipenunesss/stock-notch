//
//  FocusTimerManager.swift
//  stockNotch
//
//  Countdown timer, or a stopwatch when the duration is zero.
//

import AppKit
import Defaults
import SwiftUI

@MainActor
final class FocusTimerManager: ObservableObject {
    static let shared = FocusTimerManager()

    enum State: Equatable {
        case idle
        case running(end: Date)
        case paused(remaining: TimeInterval)
        case counting(start: Date)
        case countingPaused(elapsed: TimeInterval)
        case finished
    }

    @Published private(set) var state: State = .idle
    /// Duration chosen while idle, in seconds. Zero starts a stopwatch.
    @Published var seconds = Defaults[.timerDefaultMinutes] * 60
    /// Full length of the current countdown, for the progress ring.
    @Published private(set) var total: TimeInterval = 0

    static let step = 5 * 60
    static let maxSeconds = 10 * 3600

    private var finishTask: Task<Void, Never>?

    private init() {}

    var isActive: Bool { state != .idle }

    var isPaused: Bool {
        switch state {
        case .paused, .countingPaused: return true
        default: return false
        }
    }

    var isStopwatch: Bool {
        switch state {
        case .counting, .countingPaused: return true
        case .idle: return seconds == 0
        default: return false
        }
    }

    /// Seconds left (countdown) or elapsed (stopwatch), for paused and idle displays.
    var displaySeconds: TimeInterval {
        switch state {
        case .idle: return TimeInterval(seconds)
        case .running(let end): return max(0, end.timeIntervalSinceNow)
        case .paused(let remaining): return remaining
        case .counting(let start): return Date().timeIntervalSince(start)
        case .countingPaused(let elapsed): return elapsed
        case .finished: return 0
        }
    }

    func increase() { set(seconds + Self.step) }
    func decrease() { set(seconds - Self.step) }
    func adjust(by deltaMinutes: Int) { set(seconds + deltaMinutes * 60) }
    func set(_ value: Int) { seconds = min(Self.maxSeconds, max(0, value)) }

    func start() {
        total = 0
        if seconds == 0 {
            finishTask?.cancel()
            state = .counting(start: Date())
        } else {
            run(until: Date().addingTimeInterval(TimeInterval(seconds)))
        }
    }

    func pause() {
        switch state {
        case .running(let end):
            finishTask?.cancel()
            state = .paused(remaining: max(0, end.timeIntervalSinceNow))
        case .counting(let start):
            state = .countingPaused(elapsed: Date().timeIntervalSince(start))
        default: break
        }
    }

    func resume() {
        switch state {
        case .paused(let remaining): run(until: Date().addingTimeInterval(remaining))
        case .countingPaused(let elapsed): state = .counting(start: Date().addingTimeInterval(-elapsed))
        default: break
        }
    }

    func addMinutes(_ extra: Int) {
        let seconds = TimeInterval(extra * 60)
        switch state {
        case .running(let end): run(until: end.addingTimeInterval(seconds))
        case .paused(let remaining): state = .paused(remaining: remaining + seconds)
        case .finished: run(until: Date().addingTimeInterval(seconds))
        default: break
        }
    }

    func stop() {
        finishTask?.cancel()
        total = 0
        seconds = Defaults[.timerDefaultMinutes] * 60
        state = .idle
    }

    private func run(until end: Date) {
        finishTask?.cancel()
        total = max(total, end.timeIntervalSinceNow)
        state = .running(end: end)
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    private func finish() {
        state = .finished
        NSSound(named: "Glass")?.play()
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, self?.state == .finished else { return }
            withAnimation(.smooth) { self?.state = .idle }
        }
    }
}
