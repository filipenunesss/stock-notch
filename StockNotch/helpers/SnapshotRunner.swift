//
//  SnapshotRunner.swift
//  StockNotch
//
//  `--snapshot` launch argument: opens the notch on every tab and saves a PNG of each to
//  ~/Downloads/StockNotchSnapshots, so the UI can be checked after a build without hovering.
//

import AppKit
import Defaults

@MainActor
enum SnapshotRunner {
    static var isRequested: Bool { CommandLine.arguments.contains("--snapshot") }

    static func run(window: NSWindow, viewModel: StockViewModel) async {
        let coordinator = StockViewCoordinator.shared
        let previousView = coordinator.currentView
        let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StockNotchSnapshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        // `--first-run --record`: dense frames of the opening, for the README demo.
        if CommandLine.arguments.contains("--first-run"), CommandLine.arguments.contains("--record") {
            let start = Date.now
            var times: [String] = []
            for i in 1...170 {
                try? await Task.sleep(for: .milliseconds(30))
                save(window, to: folder.appendingPathComponent(String(format: "rec-%03d.png", i)))
                times.append(String(format: "%.3f", Date.now.timeIntervalSince(start)))
            }
            try? times.joined(separator: "\n").write(to: folder.appendingPathComponent("rec-times.txt"), atomically: true, encoding: .utf8)
            return
        }
        if CommandLine.arguments.contains("--first-run") {
            var sizes: [String] = ["ax app=\(AXIsProcessTrusted()) helper=\(await XPCHelperClient.shared.isAccessibilityAuthorized()) controller=\(Defaults[.mediaController].rawValue)"]
            defer { try? sizes.joined(separator: "\n").write(to: folder.appendingPathComponent("real-sizes.txt"), atomically: true, encoding: .utf8) }
            // The real first launch is running: record it as it plays.
            for i in 1...30 {
                try? await Task.sleep(for: .milliseconds(250))
                save(window, to: folder.appendingPathComponent(String(format: "real-%02d.png", i)))
                sizes.append("\(i) \(Int(viewModel.notchSize.width))x\(Int(viewModel.notchSize.height)) intro=\(coordinator.introRunning) setup=\(coordinator.setupRunning) state=\(viewModel.notchState)")
            }
            return
        }
        try? await Task.sleep(for: .seconds(3))
        let tabs: [(NotchViews, String)] = [(.home, "home"), (.timer, "timer"), (.shelf, "shelf")]
        for (tab, name) in tabs {
            coordinator.currentView = tab
            viewModel.open()
            // Sample the size for a while: a stable tab keeps one value, a shaking one keeps changing.
            var sizes: [String] = []
            for _ in 0..<30 {
                try? await Task.sleep(for: .milliseconds(100))
                sizes.append("\(Int(viewModel.notchSize.width))x\(Int(viewModel.notchSize.height))")
            }
            try? sizes.joined(separator: "\n").write(to: folder.appendingPathComponent("\(name)-sizes.txt"), atomically: true, encoding: .utf8)
            save(window, to: folder.appendingPathComponent("\(name).png"))
        }
        viewModel.close()

        // AirDrop queue: one file, then three, and the queue must survive the notch closing in between.
        let share = QuickShareService.shared
        let saved = share.pendingFiles
        let samples = [Bundle.main.bundleURL, URL(fileURLWithPath: "/System/Applications/Calendar.app"), URL(fileURLWithPath: "/System/Applications/Preview.app")]
        coordinator.currentView = .shelf
        for (count, name) in [(1, "airdrop-1"), (3, "airdrop-3")] {
            share.pendingFiles = Array(samples.prefix(count))
            viewModel.open()
            try? await Task.sleep(for: .milliseconds(800))
            save(window, to: folder.appendingPathComponent("\(name).png"))
            viewModel.close()
            try? await Task.sleep(for: .milliseconds(800))
            viewModel.open()
            try? await Task.sleep(for: .milliseconds(800))
            save(window, to: folder.appendingPathComponent("\(name)-reopened.png"))
            viewModel.close()
            try? await Task.sleep(for: .milliseconds(500))
        }
        share.pendingFiles = saved
        coordinator.currentView = previousView

        // First run: intro frames, then the setup the intro grows into. Nothing is saved, so the real first run still happens.
        try? await Task.sleep(for: .seconds(1))
        coordinator.introRunning = true
        viewModel.open()
        for (ms, name) in [(150, "intro-1"), (500, "intro-2"), (1000, "intro-3")] {
            try? await Task.sleep(for: .milliseconds(ms == 150 ? 150 : 400))
            save(window, to: folder.appendingPathComponent("\(name).png"))
        }
        try? await Task.sleep(for: .seconds(2))
        save(window, to: folder.appendingPathComponent("setup.png"))
        coordinator.introRunning = false
        coordinator.setupRunning = false
        viewModel.close()
    }

    private static func save(_ window: NSWindow, to url: URL) {
        guard let view = window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
