//
//  FirstRunView.swift
//  StockNotch
//

import AppKit
import Defaults
import EventKit
import StockNotchKit
import SwiftUI

// MARK: - Permissions

enum SetupPermission: CaseIterable, Identifiable {
    case calendar, music, accessibility

    var id: Self { self }

    var name: String {
        switch self {
        case .calendar: "Calendar"
        case .music: "Music"
        case .accessibility: "Accessibility"
        }
    }

    /// What the permission gives, as the step's headline.
    var title: String {
        switch self {
        case .calendar: "Your day at a glance"
        case .music: "Your music, in control"
        case .accessibility: "Volume and brightness in the notch"
        }
    }

    var why: String {
        switch self {
        case .calendar: "See today's events right in the notch."
        case .music: "Pause, skip and see what's playing."
        case .accessibility: "Turn on Stock Notch in Settings to see the controls here."
        }
    }

    var appPath: String {
        switch self {
        case .calendar: "/System/Applications/Calendar.app"
        case .music:
            if Defaults[.mediaController] == .spotify,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
                url.path
            } else {
                "/System/Applications/Music.app"
            }
        case .accessibility: "/System/Applications/System Settings.app"
        }
    }

    /// Privacy pane in System Settings, for permissions that were denied or can only be granted there.
    var settingsURL: URL? {
        let pane: String
        switch self {
        case .calendar: pane = "Privacy_Calendars"
        case .music: pane = "Privacy_Automation"
        case .accessibility: pane = "Privacy_Accessibility"
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")
    }

    /// Music apps that the selected controller drives with Apple Events. Now Playing needs no permission,
    /// unless this macOS no longer offers it and the app falls back to Apple Music.
    static var musicBundleID: String? {
        switch Defaults[.mediaController] {
        case .nowPlaying: MusicManager.shared.isNowPlayingDeprecated ? "com.apple.Music" : nil
        case .appleMusic: "com.apple.Music"
        case .spotify: "com.spotify.client"
        }
    }
}

@MainActor
final class SetupModel: ObservableObject {
    enum State: Equatable { case unknown, granted, denied }

    @Published private(set) var states: [SetupPermission: State] = [:]
    @Published private(set) var requesting: SetupPermission?
    private var accessibilityGranted = AXIsProcessTrusted()
    /// When System Settings was opened for Accessibility, to tell a stale list entry from a user who hasn't switched it on yet.
    @Published private(set) var accessibilityOpenedAt: Date?
    private var polling: Task<Void, Never>?

    /// Music only asks when the chosen source is driven by Apple Events; Now Playing reads every player without it.
    var visible: [SetupPermission] { SetupPermission.allCases.filter { $0 != .music || SetupPermission.musicBundleID != nil } }
    var grantedCount: Int { visible.filter { states[$0] == .granted }.count }
    var allGranted: Bool { grantedCount == visible.count }

    func start() {
        refresh()
        polling?.cancel()
        // Some answers arrive outside the app (System Settings, the Automation prompt): keep the chips in step.
        polling = Task { [weak self] in
            while !Task.isCancelled {
                // Checked in the app itself: it owns the media key event tap, and the call can't hang like an XPC round trip.
                self?.accessibilityGranted = AXIsProcessTrusted()
                self?.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func stop() { polling?.cancel() }

    func refresh() {
        var new: [SetupPermission: State] = [:]
        for p in SetupPermission.allCases { new[p] = state(of: p) }
        if new != states { withAnimation(.smooth(duration: 0.25)) { states = new } }
    }

    private func state(of p: SetupPermission) -> State {
        switch p {
        case .calendar: return Self.state(EKEventStore.authorizationStatus(for: .event))
        case .music:
            guard let id = SetupPermission.musicBundleID else { return .granted }
            return Self.automation(id)
        case .accessibility: return accessibilityGranted ? .granted : .unknown
        }
    }

    private static func state(_ status: EKAuthorizationStatus) -> State {
        switch status {
        case .fullAccess, .authorized: .granted
        case .denied, .restricted, .writeOnly: .denied
        default: .unknown
        }
    }

    /// Reads the Automation answer without prompting. An app that isn't running reports nothing, so it counts as unknown.
    static func automation(_ bundleID: String) -> State {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        switch AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, false) {
        case noErr: return .granted
        case OSStatus(errAEEventNotPermitted): return .denied
        default: return .unknown
        }
    }

    func tap(_ p: SetupPermission) {
        switch states[p] {
        case .granted: return
        case .denied: if let url = p.settingsURL { NSWorkspace.shared.open(url) }
        default: Task { await request(p) }
        }
    }

    /// What the main button does for a permission: ask, or open System Settings when only it can grant.
    func act(_ p: SetupPermission) async {
        switch states[p] {
        case .granted: return
        case .denied: if let url = p.settingsURL { NSWorkspace.shared.open(url) }
        default:
            await request(p)
        }
    }

    func requestAll() {
        Task {
            // One system prompt at a time; Accessibility goes last because it sends the user to System Settings.
            for p in visible where states[p] == .unknown {
                await request(p)
            }
        }
    }

    private func request(_ p: SetupPermission) async {
        requesting = p
        defer { requesting = nil; refresh() }
        switch p {
        // Through the manager, so its calendars and events reload as soon as access is given.
        case .calendar: await CalendarManager.shared.checkCalendarAuthorization()
        case .music:
            guard let id = SetupPermission.musicBundleID else { return }
            await Self.askAutomation(id)
        case .accessibility:
            // Registers the app in the Accessibility list, then shows it; the switch can only be turned on there.
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            XPCHelperClient.shared.requestAccessibilityAuthorization()
            if let url = p.settingsURL { NSWorkspace.shared.open(url) }
            accessibilityOpenedAt = .now
        }
    }

    /// The Automation prompt needs the target running; launch it hidden if it isn't.
    private static func askAutomation(_ bundleID: String) async {
        if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.hides = true
            _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: config)
            try? await Task.sleep(for: .seconds(1))
        }
        await Task.detached {
            let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
            _ = AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, true)
        }.value
    }
}

// MARK: - First run

/// The first open: the S assembles in the notch, then the notch grows into the permissions setup.
struct FirstRunView: View {
    @EnvironmentObject private var vm: StockViewModel
    @ObservedObject private var coordinator = StockViewCoordinator.shared
    /// The setup appears only once the notch has finished growing, so it is never laid out in a smaller notch.
    @State private var setupVisible = false

    var body: some View {
        ZStack {
            if coordinator.introRunning {
                IntroView { showSetup() }
                    .transition(.opacity)
            } else if coordinator.setupRunning && setupVisible {
                SetupView { finish() }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            if coordinator.setupRunning { await revealSetup() }
        }
    }

    private func showSetup() {
        withAnimation(.smooth(duration: 0.2)) {
            coordinator.introRunning = false
            coordinator.setupRunning = true
        }
        vm.refreshOpenSize(animation: .spring(response: 0.5, dampingFraction: 1))
        Task { await revealSetup() }
    }

    private func revealSetup() async {
        try? await Task.sleep(for: .milliseconds(380))
        withAnimation(.smooth(duration: 0.3)) { setupVisible = true }
    }

    private func finish() {
        coordinator.setupRunning = false
        coordinator.firstLaunch = false
        withAnimation(.smooth(duration: 0.3)) { vm.close() }
    }
}

/// The opening, timed to the startup sound (~4.7 s). Drops of liquid (metaballs: blurred shapes cut at an alpha
/// threshold, so nearby drops fuse) drift into the notch, run into the places the S will fill and fuse into it;
/// the surface then sharpens into the exact symbol and settles to white.
struct IntroView: View {
    let onFinish: () -> Void
    @EnvironmentObject private var vm: StockViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var leaving = false

    private static let size: CGFloat = 54
    private static let canvas = CGSize(width: 320, height: 110)
    /// "Gelo": white, silver and pale blue, close to monochrome.
    private let colors: [Color] = [.white, Color(red: 0.84, green: 0.91, blue: 1), Color(red: 0.66, green: 0.71, blue: 0.77)]

    private struct Drop { let from: CGPoint; let to: CGPoint; let radius: CGFloat; let delay: Double; let phase: Double }
    /// Each drop starts somewhere across the notch and ends inside a part of the S (offsets from its center).
    private static let drops: [Drop] = [
        .init(from: .init(x: -120, y: -8), to: .init(x: -13, y: -15), radius: 17, delay: 0.00, phase: 0.0),
        .init(from: .init(x: -60, y: 30), to: .init(x: 3, y: -16), radius: 14, delay: 0.12, phase: 1.3),
        .init(from: .init(x: 70, y: -26), to: .init(x: 19, y: -23), radius: 10, delay: 0.24, phase: 2.1),
        .init(from: .init(x: 125, y: 12), to: .init(x: 13, y: 15), radius: 17, delay: 0.06, phase: 0.7),
        .init(from: .init(x: 40, y: 34), to: .init(x: -3, y: 16), radius: 14, delay: 0.18, phase: 2.8),
        .init(from: .init(x: -95, y: 26), to: .init(x: -19, y: 23), radius: 10, delay: 0.30, phase: 1.9),
    ]

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = reduceMotion ? 4 : timeline.date.timeIntervalSince(start)
            ZStack {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .mask { liquid(at: t) }
                    .shadow(color: .white.opacity(0.18 * Self.ramp(t, 0.4, 1.2)), radius: 14)
                    .opacity(1 - Self.ramp(t, 3.3, 3.9))
                // The exact symbol takes over once the liquid has settled, so the corners end crisp.
                SymbolOutline()
                    .fill(.white)
                    .frame(width: Self.size, height: Self.size)
                    .opacity(Self.ramp(t, 3.0, 3.9))
            }
            .frame(width: Self.canvas.width, height: Self.canvas.height)
        }
        .opacity(leaving ? 0 : 1)
        .blur(radius: leaving ? 4 : 0)
        .scaleEffect(leaving && !reduceMotion ? 0.98 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The S sits well clear of the camera housing, which shows no pixels.
        .padding(.top, vm.effectiveClosedNotchHeight + 22 + Self.size / 2 - Self.canvas.height / 2)
        .onAppear { start = .now }
        .task { await play() }
    }

    private func liquid(at t: Double) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // Blur shrinks as the liquid settles, so the surface tension pulls the S's edges tight.
            let blur = 9 - 7 * Self.ramp(t, 2.4, 3.4)
            context.addFilter(.alphaThreshold(min: 0.5, color: .white))
            context.addFilter(.blur(radius: blur))
            context.drawLayer { layer in
                for d in Self.drops {
                    let travel = Self.ease(Self.ramp(t, 0.15 + d.delay, 2.3 + d.delay))
                    let wobble = CGFloat(sin(t * 2.4 + d.phase)) * 3 * (1 - travel)
                    let x = d.from.x + (d.to.x - d.from.x) * travel + wobble
                    let y = d.from.y + (d.to.y - d.from.y) * travel + wobble * 0.6
                    // Drops grow in as they pour, then drain into the S.
                    let r = d.radius * Self.ramp(t, d.delay, 0.7 + d.delay) * (1 - 0.85 * Self.ramp(t, 2.3, 3.2))
                    let rect = CGRect(x: center.x + x - r, y: center.y + y - r, width: 2 * r, height: 2 * r)
                    layer.fill(Path(ellipseIn: rect), with: .color(.white))
                }
                // The S itself rises out of the pooled drops.
                let grow = Self.ease(Self.ramp(t, 1.5, 3.0))
                if grow > 0 {
                    let side = Self.size * (0.55 + 0.45 * grow)
                    let rect = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
                    layer.opacity = 1
                    layer.fill(SymbolOutline().path(in: rect), with: .color(.white.opacity(grow)))
                }
            }
        }
        .opacity(Self.ramp(t, 0, 0.6))
    }

    /// 0 before `a`, 1 after `b`, linear between.
    private static func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double { min(max((t - a) / (b - a), 0), 1) }
    /// Ease in-out (cubic), for motion that starts and lands softly.
    private static func ease(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }

    private func play() async {
        // A cancelled task means the intro was taken down (closed, or the print runner moved on): don't start the setup.
        do {
            try await Task.sleep(for: .milliseconds(reduceMotion ? 2400 : 4300))
            withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.4)) { leaving = true }
            try await Task.sleep(for: .milliseconds(380))
        } catch { return }
        onFinish()
    }
}

/// One permission at a time: the app icons sit in a row, the current one large in the center, and the row slides on.
struct SetupView: View {
    let onFinish: () -> Void
    @StateObject private var model = SetupModel()
    @EnvironmentObject private var vm: StockViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var started = false
    /// Ticks so the stale-entry hint can appear without other state changing.
    @State private var now = Date.now

    private let slot: CGFloat = 64
    /// "Gelo", shared with the intro: white, pale blue, silver.
    private static let ice = LinearGradient(colors: [.white, Color(red: 0.84, green: 0.91, blue: 1), Color(red: 0.66, green: 0.71, blue: 0.77)], startPoint: .topLeading, endPoint: .bottomTrailing)
    private static let iceTint = Color(red: 0.84, green: 0.91, blue: 1)
    private var steps: [SetupPermission] { model.visible }
    private var isDone: Bool { index >= steps.count }
    private var grantedSteps: [Bool] { steps.map { model.states[$0] == .granted } }
    private var current: SetupPermission? { isDone ? nil : steps[index] }

    var body: some View {
        VStack(spacing: 0) {
            carousel
                .frame(height: 92)
                .padding(.top, vm.effectiveClosedNotchHeight + 18)
            texts
                .padding(.top, 16)
            Spacer(minLength: 12)
            actions
                .padding(.bottom, 6)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            // Cold light falling from the notch.
            EllipticalGradient(colors: [Self.iceTint.opacity(0.16), Self.iceTint.opacity(0.05), .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(width: 460, height: 240)
                .offset(y: -60)
                .allowsHitTesting(false)
        }
        .onAppear {
            model.start()
            // Start on the first permission that still needs an answer.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                index = SetupFlow.start(granted: grantedSteps)
                started = true
            }
            // Print mode: jump to the end to record the ring.
            if SnapshotRunner.isRequested, CommandLine.arguments.contains("--setup-done") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { withAnimation(slide) { index = steps.count } }
            }
        }
        .onDisappear { model.stop() }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { now = $0 }
        .onChange(of: current.map { model.states[$0] }) { _, state in
            // Granted here or in System Settings: let the check land, then move on.
            guard started, state == .some(.granted) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { advance() }
        }
    }

    /// The row of icons, the current one large in the center; at the end, the whole row at rest.
    private var carousel: some View {
        let center = isDone ? CGFloat(steps.count - 1) / 2 : CGFloat(index)
        return HStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element) { i, p in
                let distance = isDone ? 1 : abs(CGFloat(i) - center)
                let size: CGFloat = isDone ? 44 : (distance == 0 ? 72 : (distance <= 1 ? 40 : 28))
                let granted = model.states[p] == .granted
                Image(nsImage: NSWorkspace.shared.icon(forFile: p.appPath))
                    .resizable()
                    .frame(width: 80, height: 80)
                    .scaleEffect(size / 80)
                    .saturation(isDone && !granted ? 0 : 1)
                    .opacity(isDone ? (granted ? 1 : 0.4) : (distance == 0 ? 1 : (distance <= 1 ? 0.45 : 0.18)))
                    .shadow(color: !isDone && distance == 0 ? Self.iceTint.opacity(0.25) : .clear, radius: 16)
                    .overlay(alignment: .bottomTrailing) {
                        if granted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: !isDone && distance == 0 ? 20 : 13))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color(red: 0.19, green: 0.82, blue: 0.35))
                                .offset(x: -(80 - size) / 2 + 4, y: -(80 - size) / 2 + 4)
                                .transition(.scale(scale: 0.85).combined(with: .opacity))
                        }
                    }
                    .frame(width: slot, height: 92)
                    .onTapGesture { if !isDone { withAnimation(slide) { index = i } } }
            }
        }
        .offset(x: (CGFloat(steps.count - 1) / 2 - center) * slot)
        .animation(slide, value: index)
        .animation(.smooth(duration: 0.3), value: model.states)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    @ViewBuilder private var texts: some View {
        VStack(spacing: 6) {
            Text(current?.title ?? (model.allGranted ? "All set!" : "Almost there!"))
                .font(.system(size: 22, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(Self.ice)
            Text(subtitle)
                .font(.system(size: 12.5))
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .id(current)
        .transition(.opacity.combined(with: .blurReplace))
        .animation(.smooth(duration: 0.3), value: current)
    }

    @ViewBuilder private var actions: some View {
        HStack(spacing: 14) {
            if let p = current {
                Button("Not now") { advance() }
                    .buttonStyle(SetupButtonStyle(prominent: false))
                Button(primaryTitle(p)) { Task { await model.act(p) } }
                    .buttonStyle(SetupButtonStyle(prominent: true))
                    .disabled(model.requesting == p || model.states[p] == .granted)
            } else {
                Button("Get started", action: onFinish)
                    .buttonStyle(SetupButtonStyle(prominent: true))
            }
        }
        .animation(.smooth(duration: 0.25), value: isDone)
    }

    private var subtitle: String {
        guard let p = current else {
            return model.allGranted
                ? "Hover over the notch whenever you like. It's already working for you."
                : "You turned on \(model.grantedCount) of \(steps.count). You can turn on the rest in Settings anytime."
        }
        if p == .accessibility, model.states[p] != .granted, let opened = model.accessibilityOpenedAt, now.timeIntervalSince(opened) > 12 {
            // A switch that is on but not recognised belongs to an older build of the app.
            return "Already on? Remove Stock Notch from the list with − and turn it on again."
        }
        return p.why
    }

    private func primaryTitle(_ p: SetupPermission) -> String {
        if model.requesting == p { return "Waiting…" }
        if model.states[p] == .denied || p == .accessibility { return "Open Settings" }
        return "Allow access"
    }

    private var slide: Animation { reduceMotion ? .smooth(duration: 0.2) : .spring(response: 0.45, dampingFraction: 1) }

    /// Next permission still unanswered; past the last one, the summary.
    private func advance() {
        let next = SetupFlow.next(after: index, granted: grantedSteps)
        withAnimation(slide) { index = next }
    }
}

private struct SetupButtonStyle: ButtonStyle {
    let prominent: Bool
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: prominent ? .semibold : .medium))
            .foregroundStyle(prominent ? Color.black : .white.opacity(0.75))
            .padding(.horizontal, prominent ? 18 : 16)
            .padding(.vertical, 8)
            .background {
                // Ice-filled primary, glass secondary.
                if prominent {
                    Capsule().fill(LinearGradient(colors: [.white, Color(red: 0.84, green: 0.91, blue: 1), Color(red: 0.66, green: 0.71, blue: 0.77)], startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    Capsule().fill(.white.opacity(0.08)).overlay(Capsule().stroke(.white.opacity(0.14)))
                }
            }
            .opacity(isEnabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.smooth(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Symbol

/// The app symbol drawn as two halves, so the intro can slide them together.
struct StockSymbol: View {
    var size: CGFloat
    var split: CGFloat = 0

    var body: some View {
        ZStack {
            SymbolHalf().fill(.white).offset(x: -split)
            SymbolHalf().fill(.white).rotationEffect(.degrees(180)).offset(x: split)
        }
        .frame(width: size, height: size)
    }
}

/// Both halves as one path, so a trim traces the whole S in one stroke.
private struct SymbolOutline: Shape {
    func path(in r: CGRect) -> Path {
        var path = SymbolHalf().path(in: r)
        let flip = CGAffineTransform(translationX: r.midX, y: r.midY).rotated(by: .pi).translatedBy(x: -r.midX, y: -r.midY)
        path.addPath(SymbolHalf().path(in: r), transform: flip)
        return path
    }
}

/// Upper half of the S, from the icon artwork (560-unit box).
private struct SymbolHalf: Shape {
    func path(in r: CGRect) -> Path {
        let k = r.width / 560
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + (x - 232) * k, y: r.minY + (y - 232) * k) }
        var path = Path()
        path.move(to: p(232, 232))
        path.addLine(to: p(792, 232))
        path.addLine(to: p(792, 300))
        path.addLine(to: p(664, 300))
        path.addQuadCurve(to: p(632, 332), control: p(632, 300))
        path.addLine(to: p(632, 414))
        path.addQuadCurve(to: p(576, 470), control: p(632, 470))
        path.addLine(to: p(288, 470))
        path.addQuadCurve(to: p(232, 414), control: p(232, 470))
        path.closeSubpath()
        return path
    }
}
