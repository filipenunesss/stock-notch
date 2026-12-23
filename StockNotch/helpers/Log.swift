//
//  Log.swift
//  StockNotch
//

import os

/// Unified logging, readable in Console.app under the app's subsystem. Debug messages cost nothing unless streamed.
enum Log {
    static let app = Logger(subsystem: "br.com.piexagency.notch", category: "app")
}
