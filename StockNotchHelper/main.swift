//
//  main.swift
//  StockNotchXPCHelper
//
//  Created by Alexander on 2025-11-16.
//

import Foundation
import Security

/// Only the containing app, as signed on disk, may talk to this unsandboxed helper.
private enum ClientRequirement {
    static let appIdentifier = "br.com.piexagency.notch"

    static var value: String {
        if let team = signingInfo(of: selfStaticCode())?[kSecCodeInfoTeamIdentifier] as? String,
           !team.isEmpty, team.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) {
            return #"identifier "\#(appIdentifier)" and anchor apple generic and certificate leaf[subject.OU] = "\#(team)""#
        }
        // Ad-hoc signed build: pin the exact code hash of the app bundle that contains this helper.
        if let cdhash = signingInfo(of: appStaticCode())?[kSecCodeInfoUnique] as? Data {
            let hex = cdhash.map { String(format: "%02x", $0) }.joined()
            return #"identifier "\#(appIdentifier)" and cdhash H"\#(hex)""#
        }
        return #"identifier "invalid.client" and anchor apple"#
    }

    private static func selfStaticCode() -> SecStaticCode? {
        var code: SecCode?
        var staticCode: SecStaticCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess else { return nil }
        return staticCode
    }

    private static func appStaticCode() -> SecStaticCode? {
        // Helper lives at App.app/Contents/XPCServices/Helper.xpc
        let appURL = Bundle.main.bundleURL
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(appURL as CFURL, [], &staticCode) == errSecSuccess else { return nil }
        return staticCode
    }

    private static func signingInfo(of code: SecStaticCode?) -> [CFString: Any]? {
        guard let code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
        else { return nil }
        return info as? [CFString: Any]
    }
}

class ServiceDelegate: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        guard newConnection.effectiveUserIdentifier == geteuid() else {
            newConnection.invalidate()
            return false
        }
        newConnection.exportedInterface = NSXPCInterface(with: (any StockNotchXPCHelperProtocol).self)
        newConnection.exportedObject = StockNotchXPCHelper()
        newConnection.resume()
        return true
    }
}

let delegate = ServiceDelegate()
let listener = NSXPCListener.service()
listener.setConnectionCodeSigningRequirement(ClientRequirement.value)
listener.delegate = delegate
listener.resume()
