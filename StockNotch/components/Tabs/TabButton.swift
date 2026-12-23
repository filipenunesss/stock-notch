//
//  TabButton.swift
//  stockNotch
//
//  Created by Hugo Persson on 2024-08-24.
//

import SwiftUI

struct TabButton: View {
    let label: String
    let icon: String
    let selected: Bool
    let onClick: () -> Void
    
    var body: some View {
        Button(action: onClick) {
            Group {
                if icon == StopwatchGlyph.name {
                    StopwatchGlyph()
                } else {
                    Image(systemName: icon)
                }
            }
            .padding(.horizontal, 15)
            .contentShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// Timer tab icon: an outlined stopwatch with its crown, side button and one hand.
struct StopwatchGlyph: View {
    static let name = "stock.stopwatch"

    var body: some View {
        // Line weight matches the regular-weight SF Symbols beside it.
        ZStack {
            Circle().stroke(.foreground, lineWidth: 1.3).frame(width: 11.5, height: 11.5)
            Capsule().fill(.foreground).frame(width: 1.3, height: 3.8).offset(y: -1.5)
            Capsule().fill(.foreground).frame(width: 3.6, height: 1.4).offset(y: -7.4)
            Capsule().fill(.foreground).frame(width: 1.4, height: 2.2).rotationEffect(.degrees(45)).offset(x: 5.3, y: -5)
        }
        .frame(width: 15, height: 15)
        .offset(y: 1)
    }
}
