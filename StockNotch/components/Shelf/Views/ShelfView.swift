//
//  ShelfView.swift
//  StockNotch
//

import SwiftUI

/// The AirDrop tab: one target that sends files with the chosen share service.
struct ShelfView: View {
    @EnvironmentObject var vm: StockViewModel

    var body: some View {
        FileShareView()
            .environmentObject(vm)
    }
}
