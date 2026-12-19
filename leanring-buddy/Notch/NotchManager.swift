//
//  NotchManager.swift
//  leanring-buddy
//
//  Manages notch window display and user preference
//

import Foundation
import AppKit
import Combine

@MainActor
class NotchManager: ObservableObject {
    static let shared = NotchManager()

    @Published var isNotchModeEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isNotchModeEnabled, forKey: "isNotchModeEnabled")
            updateWindowMode()
        }
    }

    private var notchWindow: NotchWindow?
    private let hasNotch: Bool

    init() {
        self.hasNotch = NotchDetector.hasNotch()
        // Disable notch mode by default - has issues with sheet presentation
        self.isNotchModeEnabled = false

        print("🎯 Notch detected: \(hasNotch), Notch mode enabled: \(isNotchModeEnabled) (disabled by default)")
    }

    func setupNotchWindow() {
        guard isNotchModeEnabled && hasNotch else { return }

        if notchWindow == nil {
            notchWindow = NotchWindow()
        }

        notchWindow?.makeKeyAndOrderFront(nil)
        print("✅ Notch window displayed")
    }

    func hideNotchWindow() {
        notchWindow?.orderOut(nil)
        notchWindow = nil
        print("🔽 Notch window hidden")
    }

    private func updateWindowMode() {
        if isNotchModeEnabled && hasNotch {
            setupNotchWindow()
            // Post notification to hide menu bar panel
            NotificationCenter.default.post(name: .switchToNotchMode, object: nil)
        } else {
            hideNotchWindow()
            // Post notification to show menu bar panel
            NotificationCenter.default.post(name: .switchToMenuBarMode, object: nil)
        }
    }

    func toggleNotchMode() {
        isNotchModeEnabled.toggle()
    }
}

// MARK: - Notifications

extension Notification.Name {
    static let switchToNotchMode = Notification.Name("switchToNotchMode")
    static let switchToMenuBarMode = Notification.Name("switchToMenuBarMode")
}
