//
//  TabSelectionView.swift
//  stockNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import Defaults
import SwiftUI

struct TabModel: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let view: NotchViews
}

let tabs = [
    TabModel(label: "Home", icon: "circle.grid.2x2.fill", view: .home),
    TabModel(label: "Timer", icon: StopwatchGlyph.name, view: .timer),
    TabModel(label: "AirDrop", icon: "personalhotspot", view: .shelf)
]

struct TabSelectionView: View {
    @ObservedObject var coordinator = StockViewCoordinator.shared
    @Namespace var animation
    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs.filter(\.isEnabled)) { tab in
                    TabButton(label: tab.label, icon: tab.icon, selected: coordinator.currentView == tab.view) {
                        withAnimation(.smooth) {
                            coordinator.currentView = tab.view
                        }
                    }
                    .frame(height: 26)
                    .foregroundStyle(tab.view == coordinator.currentView ? .white : .gray)
                    .background {
                        if tab.view == coordinator.currentView {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                        } else {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                                .hidden()
                        }
                    }
            }
        }
        .clipShape(Capsule())
    }
}

#Preview {
    StockHeader().environmentObject(StockViewModel())
}

extension TabModel {
    var isEnabled: Bool { view.isEnabled }
}

extension NotchViews {
    /// Whether the tab is turned on in Settings.
    var isEnabled: Bool {
        switch self {
        case .home: true
        case .timer: Defaults[.showTimerTab]
        case .shelf: Defaults[.stockShelf]
        }
    }
}

/// How every tab's content comes in: a fade with a slight scale, the same reveal the Timer uses between states.
struct TabEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97)
            .onAppear { withAnimation(.smooth(duration: 0.25)) { shown = true } }
    }
}
