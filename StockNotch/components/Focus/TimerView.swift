//
//  TimerView.swift
//  stockNotch
//
//  Timer tab.
//

import StockNotchKit
import SwiftUI

// MARK: - Timer

struct TimerPanel: View {
    @ObservedObject private var timer = FocusTimerManager.shared
    @State private var typing = false

    private static let presets = [5, 15, 25, 45]

    var body: some View {
        HStack(spacing: 0) {
            leadingButton
            Spacer(minLength: 16)
            Group {
                if timer.state == .idle {
                    VStack(spacing: 12) {
                        if typing {
                            TimerTypedEntry(seconds: $timer.seconds, onSubmit: {
                                typing = false
                                timer.start()
                            }, onDone: { typing = false })
                            .frame(height: 72)
                        } else {
                            TimerWheels(seconds: $timer.seconds, onEdit: { typing = true })
                        }
                        presetBadges
                    }
                } else {
                    TimerRing(timer: timer)
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
            Spacer(minLength: 16)
            trailingButton
        }
        .animation(.smooth(duration: 0.25), value: timer.state == .idle)
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Same tray as the AirDrop tab.
        .background(.white.opacity(0.06), in: .rect(cornerRadius: 18, style: .continuous))
    }

    private var presetBadges: some View {
        HStack(spacing: 8) {
            ForEach(Self.presets, id: \.self) { minutes in
                Button("\(minutes) min") {
                    typing = false
                    withAnimation(.smooth(duration: 0.3)) { timer.set(minutes * 60) }
                }
                .buttonStyle(BadgeStyle(isSelected: timer.seconds == minutes * 60))
            }
        }
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch timer.state {
        case .idle:
            Color.clear.frame(width: 64, height: 64)
        case .finished:
            MinimalTimerButton(systemImage: "plus", label: "5 more minutes", tint: .gray) { timer.addMinutes(5) }
        default:
            MinimalTimerButton(systemImage: "stop.fill", label: "Stop timer", tint: .gray, action: timer.stop)
        }
    }

    @ViewBuilder
    private var trailingButton: some View {
        switch timer.state {
        case .idle:
            MinimalTimerButton(systemImage: "play.fill", label: "Start", tint: .green) {
                typing = false
                timer.start()
            }
        case .finished:
            MinimalTimerButton(systemImage: "checkmark", label: "OK", tint: .green, action: timer.stop)
        default:
            if timer.isPaused {
                MinimalTimerButton(systemImage: "play.fill", label: "Resume", tint: .green, action: timer.resume)
            } else {
                MinimalTimerButton(systemImage: "pause.fill", label: "Pause", tint: .orange, action: timer.pause)
            }
        }
    }
}

/// Hours, minutes and seconds wheels like the iPhone Clock timer.
private struct TimerWheels: View {
    @Binding var seconds: Int
    let onEdit: () -> Void
    private let rowHeight: CGFloat = 24

    var body: some View {
        HStack(spacing: 4) {
            WheelColumn(value: binding(\.hours), range: 0..<24, unit: "h", rowHeight: rowHeight, onEdit: onEdit)
            WheelColumn(value: binding(\.minutes), range: 0..<60, unit: "min", rowHeight: rowHeight, onEdit: onEdit)
            WheelColumn(value: binding(\.secs), range: 0..<60, unit: "s", rowHeight: rowHeight, onEdit: onEdit)
        }
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.white.opacity(0.09))
                .frame(height: rowHeight + 2)
        }
        .frame(height: rowHeight * 3)
        .help("Scroll to adjust, or click the value to type")
    }

    private struct Parts { var hours: Int; var minutes: Int; var secs: Int }

    private func binding(_ key: WritableKeyPath<Parts, Int>) -> Binding<Int> {
        Binding {
            Parts(hours: seconds / 3600, minutes: seconds % 3600 / 60, secs: seconds % 60)[keyPath: key]
        } set: { newValue in
            var parts = Parts(hours: seconds / 3600, minutes: seconds % 3600 / 60, secs: seconds % 60)
            parts[keyPath: key] = newValue
            let total = parts.hours * 3600 + parts.minutes * 60 + parts.secs
            if total != seconds { seconds = total }
        }
    }
}

private struct WheelColumn: View {
    @Binding var value: Int
    let range: Range<Int>
    let unit: LocalizedStringKey
    let rowHeight: CGFloat
    let onEdit: () -> Void
    @State private var position: Int?

    var body: some View {
        HStack(spacing: 4) {
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(range, id: \.self) { number in
                        Text("\(number)")
                            .font(.system(size: 19, weight: .regular).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 34, height: rowHeight, alignment: .trailing)
                            .contentShape(.rect)
                            .onTapGesture {
                                if number == value { onEdit() } else { withAnimation(.smooth(duration: 0.25)) { position = number } }
                            }
                            .scrollTransition(.interactive, axis: .vertical) { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1 : 0.35)
                                    .scaleEffect(y: phase.isIdentity ? 1 : 0.82, anchor: phase.value < 0 ? .bottom : .top)
                                    .scaleEffect(phase.isIdentity ? 1 : 0.92, anchor: .trailing)
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.never)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position, anchor: .center)
            .contentMargins(.vertical, rowHeight, for: .scrollContent)
            .frame(width: 36, height: rowHeight * 3)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.3),
                    .init(color: .black, location: 0.7),
                    .init(color: .clear, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }

            Text(unit)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, alignment: .leading)
                .contentShape(.rect)
                .onTapGesture(perform: onEdit)
        }
        .onAppear { position = value }
        .onChange(of: position) { _, new in
            if let new, new != value { value = new }
        }
        .onChange(of: value) { _, new in
            if position != new { withAnimation(.smooth(duration: 0.3)) { position = new } }
        }
        .accessibilityElement()
        .accessibilityLabel(unit)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(range.upperBound - 1, value + 1)
            case .decrement: value = max(range.lowerBound, value - 1)
            @unknown default: break
            }
        }
    }
}

/// Typed duration, filled from the right like the microwave: "2500" reads 25:00.
private struct TimerTypedEntry: View {
    @Binding var seconds: Int
    let onSubmit: () -> Void
    let onDone: () -> Void
    @State private var digits = ""
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var previous = 0

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                HStack(spacing: 3) {
                    formatted
                    BlinkingCaret(height: 30, steady: reduceMotion)
                }
                TextField("", text: $digits)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .foregroundStyle(.clear)
                    .tint(.clear)
                    .onSubmit(onSubmit)
                    .onExitCommand(perform: finish)
                    .onChange(of: digits) { _, value in
                        let clean = String(value.filter(\.isNumber).drop { $0 == "0" }.prefix(6))
                        if clean != value { digits = clean }
                        let number = Int(clean) ?? 0
                        seconds = min(FocusTimerManager.maxSeconds,
                                      number / 10000 * 3600 + number / 100 % 100 * 60 + number % 100)
                    }
            }
            .frame(width: 200, height: 40)
            Text("Type a time and press Return")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
        .onAppear {
            previous = seconds
            seconds = 0
            // The notch panel only becomes key when a text view is clicked, so make it key before focusing.
            if let window = NSApp.windows.first(where: { $0 is StockNotchSkyLightWindow && $0.isVisible }) {
                StockNotchSkyLightWindow.allowsKeyboardInput = true
                window.makeKey()
            }
            DispatchQueue.main.async { focused = true }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { finish() }
        }
    }

    /// Leaving without typing keeps the value the wheels had.
    private func finish() {
        if digits.isEmpty { seconds = previous }
        onDone()
    }

    private var formatted: some View {
        let padded = String(repeating: "0", count: max(0, 3 - digits.count)) + digits
        let chars = Array(padded)
        let typedStart = chars.count - digits.count
        var text = Text("")
        for (index, char) in chars.enumerated() {
            let fromEnd = chars.count - index
            let color = index >= typedStart ? Color.white : Color(white: 0.32)
            if index > 0 && (fromEnd == 2 || fromEnd == 4) { text = text + Text(":").foregroundStyle(color) }
            text = text + Text(String(char)).foregroundStyle(color)
        }
        return text
            .font(.system(size: 34, weight: .light, design: .rounded).monospacedDigit())
            .contentTransition(.numericText())
            .animation(.snappy(duration: 0.18), value: digits)
    }
}

/// Text-cursor style blink, so it is obvious the field is waiting for keys.
private struct BlinkingCaret: View {
    let height: CGFloat
    var steady = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.53)) { context in
            let on = steady || Int(context.date.timeIntervalSinceReferenceDate / 0.53) % 2 == 0
            Capsule()
                .fill(.orange)
                .frame(width: 2.5, height: height)
                .opacity(on ? 1 : 0)
                .animation(.easeInOut(duration: 0.12), value: on)
        }
    }
}

/// Countdown with a draining ring, like the running iPhone timer.
private struct TimerRing: View {
    @ObservedObject var timer: FocusTimerManager

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            ZStack {
                Circle().stroke(.white.opacity(0.1), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(timer.isPaused ? Color(white: 0.5) : .orange,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.5), value: progress)
                TimerReadout(timer: timer, size: 17, color: .white)
            }
        }
        .frame(width: 92, height: 92)
    }

    private var progress: CGFloat {
        if timer.isStopwatch { return 1 }
        guard timer.total > 0 else { return 0 }
        return CGFloat(min(1, max(0, timer.displaySeconds / timer.total)))
    }
}

/// Small round icon button used while the timer runs.
private struct MinimalTimerButton: View {
    enum Tint { case gray, green, orange }

    let systemImage: String
    let label: LocalizedStringKey
    let tint: Tint
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(MinimalTimerButtonStyle(tint: tint))
        .help(label)
        .accessibilityLabel(label)
        .frame(width: 64, height: 64)
    }
}

private struct MinimalTimerButtonStyle: ButtonStyle {
    let tint: MinimalTimerButton.Tint
    @State private var hovering = false

    private var color: Color {
        switch tint {
        case .gray: return Color(white: 0.8)
        case .green: return Color(red: 0.19, green: 0.82, blue: 0.35)
        case .orange: return .orange
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(color)
            .frame(width: 38, height: 38)
            .background(tint == .gray ? Color(white: hovering ? 0.26 : 0.2) : color.opacity(hovering ? 0.28 : 0.2), in: .circle)
            .contentShape(.circle)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: hovering)
            .onHover { hovering = $0 }
    }
}


private struct BadgeStyle: ButtonStyle {
    let isSelected: Bool
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(isSelected ? Color.orange : Color(white: hovering ? 0.95 : 0.75))
            .padding(.horizontal, 11)
            .frame(height: 24)
            .background(isSelected ? Color.orange.opacity(0.18) : .white.opacity(hovering ? 0.12 : 0.07), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isSelected)
            .onHover { hovering = $0 }
    }
}

struct TimerReadout: View {
    @ObservedObject var timer: FocusTimerManager
    var size: CGFloat = 34
    var color: Color = .orange

    var body: some View {
        Group {
            switch timer.state {
            case .running(let end):
                Text(timerInterval: Date.now...max(end, .now), countsDown: true)
            case .counting(let start):
                Text(timerInterval: start...Date.distantFuture, countsDown: false)
            case .finished:
                Text("0:00")
            default:
                Text(TimerText.format(Int(timer.displaySeconds.rounded())))
            }
        }
        .font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
        .foregroundStyle(timer.isPaused ? .secondary : color)
        .contentTransition(.numericText())
        .animation(.snappy(duration: 0.2), value: timer.seconds)
    }
}
