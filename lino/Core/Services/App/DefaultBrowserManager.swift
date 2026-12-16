//
//  DefaultBrowserManager.swift
//  lino
//
//  Created by keni on 9/30/25.
//

import AppKit
import Combine

class DefaultBrowserManager: ObservableObject {
    static let shared = DefaultBrowserManager()

    @Published var isDefault: Bool = false

    private var activeObserver: NSObjectProtocol?
    private let checkQueue = DispatchQueue(label: "com.linobrowser.default-browser-check", qos: .utility)

    private init() {
        refreshAsync()
        // Event-driven check whenever user returns to Lino (e.g. from System Settings)
        activeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshAsync()
        }
    }

    deinit {
        if let activeObserver {
            NotificationCenter.default.removeObserver(activeObserver)
        }
    }

    func refreshAsync() {
        checkQueue.async { [weak self] in
            let newValue = Self.checkIsDefault()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if newValue != self.isDefault {
                    self.isDefault = newValue
                }
            }
        }
    }

    static func checkIsDefault(
        bundleIdentifier: String? = Bundle.main.bundleIdentifier,
        resolveApp: (URL) -> URL? = { NSWorkspace.shared.urlForApplication(toOpen: $0) }
    ) -> Bool {
        guard let bundleIdentifier else { return false }
        for scheme in ["http", "https"] {
            guard let testURL = URL(string: "\(scheme)://example.com"),
                  let appURL = resolveApp(testURL),
                  Bundle(url: appURL)?.bundleIdentifier == bundleIdentifier
            else {
                return false
            }
        }
        return true
    }

    static func requestSetAsDefault() {
        let appURL = Bundle.main.bundleURL
        let bundleID = Bundle.main.bundleIdentifier
        // Modern NSWorkspace API prompts once and atomically updates http/https/html/default-browser.
        NSWorkspace.shared.setDefaultApplication(at: appURL, toOpenURLsWithScheme: "http") { error in
            if error == nil,
               let bundleID,
               let httpsURL = URL(string: "https://example.com"),
               NSWorkspace.shared.urlForApplication(toOpen: httpsURL).flatMap(Bundle.init(url:))?.bundleIdentifier != bundleID
            {
                NSWorkspace.shared.setDefaultApplication(at: appURL, toOpenURLsWithScheme: "https") { _ in
                    DefaultBrowserManager.shared.refreshAsync()
                }
                return
            }
            DefaultBrowserManager.shared.refreshAsync()
        }
    }
}
