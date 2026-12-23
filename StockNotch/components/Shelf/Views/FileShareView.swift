//
//  FileShareView.swift
//  StockNotch
//

import AppKit
import Defaults
import SwiftUI

/// The AirDrop tray: choose files as many times as needed, review them, then send them together.
struct FileShareView: View {
    @EnvironmentObject private var vm: StockViewModel
    @StateObject private var quickShare = QuickShareService.shared
    @Default(.quickShareProvider) var quickShareProvider: String

    @State private var hostView: NSView?
    @State private var hovering = false

    private var selectedProvider: QuickShareProvider {
        quickShare.availableProviders.first(where: { $0.id == quickShareProvider }) ?? QuickShareProvider(id: "System Share Menu", imageData: nil, supportsRawText: true)
    }

    private var pending: [URL] { quickShare.pendingFiles }

    private var providerName: String {
        selectedProvider.id == "System Share Menu" ? "Share" : selectedProvider.id
    }

    var body: some View {
        HStack(spacing: 14) {
            providerBadge
            if pending.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(providerName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Click to choose files to send")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.5))
                }
                Spacer(minLength: 0)
            } else {
                fileStrip
                actions
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white.opacity(hovering && pending.isEmpty ? 0.09 : 0.06), in: .rect(cornerRadius: 18, style: .continuous))
        .contentShape(.rect(cornerRadius: 18, style: .continuous))
        .onTapGesture { if pending.isEmpty { addFiles() } }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .animation(.smooth(duration: 0.25), value: pending)
        .background(NSViewHost(view: $hostView))
    }

    private var providerBadge: some View {
        ZStack {
            Group {
                if let icon = providerIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.09), in: .circle)
                }
            }
            .frame(width: 44, height: 44)

            if quickShare.isPickerOpen {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.4), in: .rect(cornerRadius: 10, style: .continuous))
            }
        }
        .help(providerName)
    }

    private var fileStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(pending, id: \.self) { url in
                    PendingFile(url: url) { quickShare.pendingFiles.removeAll { $0 == url } }
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .padding(.vertical, 6)
        }
        .scrollIndicators(.never)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actions: some View {
        VStack(spacing: 6) {
            Button(action: send) {
                Text(pending.count == 1 ? "Send" : "Send \(pending.count)")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 84, height: 28)
                    .background(Color.accentColor, in: .capsule)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            HStack(spacing: 6) {
                IconButton(systemImage: "plus", help: "Add files", action: addFiles)
                IconButton(systemImage: "xmark", help: "Clear") { quickShare.pendingFiles.removeAll() }
            }
        }
    }

    /// AirDrop gets its real app icon; other services use the image they provide.
    private var providerIcon: NSImage? {
        if selectedProvider.id == "AirDrop" {
            return NSWorkspace.shared.icon(forFile: "/System/Library/CoreServices/Finder.app/Contents/Applications/AirDrop.app")
        }
        return selectedProvider.imageData.flatMap(NSImage.init(data:))
    }

    // MARK: - Actions

    private func addFiles() {
        quickShare.pickFiles(for: selectedProvider)
    }

    private func send() {
        let urls = pending
        Task {
            await quickShare.shareFilesOrText(urls, using: selectedProvider, from: hostView)
            quickShare.pendingFiles.removeAll()
        }
    }
}

private struct PendingFile: View {
    let url: URL
    let onRemove: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 40, height: 40)
            Text(url.lastPathComponent)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 64)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .gray)
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
            .opacity(hovering ? 1 : 0)
            .offset(x: -4, y: -4)
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .help(url.lastPathComponent)
    }
}

private struct IconButton: View {
    let systemImage: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 39, height: 24)
                .background(.white.opacity(0.08), in: .capsule)
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Host NSView extractor for anchoring share sheet

private struct NSViewHost: NSViewRepresentable {
    @Binding var view: NSView?

    func makeNSView(context: Context) -> NSView {
        let v = NSView(frame: .zero)
        DispatchQueue.main.async { self.view = v }
        return v
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { self.view = nsView }
    }
}
