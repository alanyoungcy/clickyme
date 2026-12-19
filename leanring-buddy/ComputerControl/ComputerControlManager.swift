//
//  ComputerControlManager.swift
//  leanring-buddy
//
//  Main manager for computer control functionality.
//  Coordinates mouse, keyboard, application, and window control.
//

import Foundation
import CoreGraphics
import AppKit
import Combine

/// Main manager for computer control operations
@MainActor
final class ComputerControlManager: ObservableObject {

    // MARK: - Properties

    /// Shared singleton instance
    static let shared = ComputerControlManager()

    /// Mouse control helper
    private let mouseHelper: MouseControlProtocol

    /// Keyboard control helper
    private let keyboardHelper: KeyboardControlProtocol

    /// Application control helper
    private let applicationHelper: ApplicationControlProtocol

    /// Window control helper
    private let windowHelper: WindowControlProtocol

    /// Whether computer control is enabled
    @Published private(set) var isEnabled: Bool = false

    /// Audit log of actions
    private var auditLog: [ComputerControlAction] = []

    // MARK: - Initialization

    init(
        mouseHelper: MouseControlProtocol = MouseHelper.shared,
        keyboardHelper: KeyboardControlProtocol = KeyboardHelper.shared,
        applicationHelper: ApplicationControlProtocol = ApplicationHelper.shared,
        windowHelper: WindowControlProtocol = WindowHelper.shared
    ) {
        self.mouseHelper = mouseHelper
        self.keyboardHelper = keyboardHelper
        self.applicationHelper = applicationHelper
        self.windowHelper = windowHelper

        // Check if permissions are available
        checkPermissions()
    }

    // MARK: - Public API

    /// Enable computer control after user confirmation
    func enable() {
        isEnabled = true
        print("🎮 ComputerControlManager: Enabled")
    }

    /// Disable computer control
    func disable() {
        isEnabled = false
        print("🛑 ComputerControlManager: Disabled")
    }

    // MARK: - Mouse Operations

    func click(at point: CGPoint, button: MouseButton = .left) async throws {
        try ensureEnabled()
        try await mouseHelper.click(at: point, button: button)
        logAction(.mouseClick(point: point, button: button))
    }

    func doubleClick(at point: CGPoint) async throws {
        try ensureEnabled()
        try await mouseHelper.doubleClick(at: point)
        logAction(.mouseDoubleClick(point: point))
    }

    func drag(from start: CGPoint, to end: CGPoint) async throws {
        try ensureEnabled()
        try await mouseHelper.drag(from: start, to: end)
        logAction(.mouseDrag(from: start, to: end))
    }

    func scroll(deltaX: Int32 = 0, deltaY: Int32) async throws {
        try ensureEnabled()
        try await mouseHelper.scroll(deltaX: deltaX, deltaY: deltaY)
        logAction(.mouseScroll(deltaX: deltaX, deltaY: deltaY))
    }

    // MARK: - Keyboard Operations

    func type(_ text: String) async throws {
        try ensureEnabled()
        try await keyboardHelper.type(text)
        logAction(.keyboardType(text: text))
    }

    func pressKey(_ key: KeyCode, modifiers: KeyModifiers = []) async throws {
        try ensureEnabled()
        try await keyboardHelper.pressKey(key, modifiers: modifiers)
        logAction(.keyboardPressKey(key: key, modifiers: modifiers))
    }

    func pressKeyCombination(_ combination: KeyCombination) async throws {
        try ensureEnabled()
        try await keyboardHelper.pressKeyCombination(combination)
        logAction(.keyboardCombination(combination: combination))
    }

    // MARK: - Application Operations

    func launchApplication(_ name: String) async throws -> AppInfo {
        try ensureEnabled()
        let appInfo = try await applicationHelper.launchApplication(name: name)
        logAction(.applicationLaunch(name: name))
        return appInfo
    }

    func switchToApplication(_ name: String) async throws {
        try ensureEnabled()
        try await applicationHelper.switchToApplication(name: name)
        logAction(.applicationSwitch(name: name))
    }

    func closeApplication(_ name: String) async throws {
        try ensureEnabled()
        try await applicationHelper.closeApplication(name: name)
        logAction(.applicationClose(name: name))
    }

    func listRunningApplications() async throws -> [AppInfo] {
        try ensureEnabled()
        return try await applicationHelper.listRunningApplications()
    }

    func getFrontmostApplication() async throws -> AppInfo? {
        try ensureEnabled()
        return try await applicationHelper.getFrontmostApplication()
    }

    // MARK: - Window Operations

    func listWindows() async throws -> [WindowInfo] {
        try ensureEnabled()
        return try await windowHelper.listWindows()
    }

    func focusWindow(id: CGWindowID) async throws {
        try ensureEnabled()
        try await windowHelper.focusWindow(id: id)
        logAction(.windowFocus(id: id))
    }

    func moveWindow(id: CGWindowID, to position: CGPoint) async throws {
        try ensureEnabled()
        try await windowHelper.moveWindow(id: id, to: position)
        logAction(.windowMove(id: id, position: position))
    }

    func resizeWindow(id: CGWindowID, to size: CGSize) async throws {
        try ensureEnabled()
        try await windowHelper.resizeWindow(id: id, to: size)
        logAction(.windowResize(id: id, size: size))
    }

    func getWindowAt(point: CGPoint) async throws -> WindowInfo? {
        try ensureEnabled()
        return try await windowHelper.getWindowAt(point: point)
    }

    // MARK: - Audit & Security

    /// Get audit log of recent actions
    func getAuditLog() -> [ComputerControlAction] {
        return auditLog
    }

    /// Clear audit log
    func clearAuditLog() {
        auditLog.removeAll()
        print("🗑️ ComputerControlManager: Cleared audit log")
    }

    // MARK: - Private Methods

    /// Ensure computer control is enabled
    private func ensureEnabled() throws {
        guard isEnabled else {
            throw ComputerControlError.permissionDenied("Computer control is not enabled")
        }
    }

    /// Check if required permissions are granted
    private func checkPermissions() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        let trusted = AXIsProcessTrustedWithOptions(options as CFDictionary)

        if !trusted {
            print("⚠️ ComputerControlManager: Accessibility permission not granted")
        }
    }

    /// Log an action to audit log
    private func logAction(_ action: ComputerControlAction) {
        auditLog.append(action)

        // Keep only last 100 actions
        if auditLog.count > 100 {
            auditLog.removeFirst(auditLog.count - 100)
        }
    }
}

// MARK: - Audit Log Types

/// Represents a computer control action for audit logging
enum ComputerControlAction: Codable {
    case mouseClick(point: CGPoint, button: MouseButton)
    case mouseDoubleClick(point: CGPoint)
    case mouseDrag(from: CGPoint, to: CGPoint)
    case mouseScroll(deltaX: Int32, deltaY: Int32)

    case keyboardType(text: String)
    case keyboardPressKey(key: KeyCode, modifiers: KeyModifiers)
    case keyboardCombination(combination: KeyCombination)

    case applicationLaunch(name: String)
    case applicationSwitch(name: String)
    case applicationClose(name: String)

    case windowFocus(id: CGWindowID)
    case windowMove(id: CGWindowID, position: CGPoint)
    case windowResize(id: CGWindowID, size: CGSize)

    var timestamp: Date { Date() }

    var description: String {
        switch self {
        case .mouseClick(let point, let button):
            return "Mouse \(button.rawValue) click at (\(point.x), \(point.y))"
        case .mouseDoubleClick(let point):
            return "Mouse double-click at (\(point.x), \(point.y))"
        case .mouseDrag(let from, let to):
            return "Mouse drag from (\(from.x), \(from.y)) to (\(to.x), \(to.y))"
        case .mouseScroll(let deltaX, let deltaY):
            return "Mouse scroll (\(deltaX), \(deltaY))"
        case .keyboardType(let text):
            return "Type: \(text.prefix(20))"
        case .keyboardPressKey(let key, let modifiers):
            return "Press key: \(key.rawValue) with modifiers: \(modifiers.rawValue)"
        case .keyboardCombination(let combination):
            return "Key combination: \(combination)"
        case .applicationLaunch(let name):
            return "Launch application: \(name)"
        case .applicationSwitch(let name):
            return "Switch to application: \(name)"
        case .applicationClose(let name):
            return "Close application: \(name)"
        case .windowFocus(let id):
            return "Focus window: \(id)"
        case .windowMove(let id, let position):
            return "Move window \(id) to (\(position.x), \(position.y))"
        case .windowResize(let id, let size):
            return "Resize window \(id) to \(size.width)x\(size.height)"
        }
    }
}
