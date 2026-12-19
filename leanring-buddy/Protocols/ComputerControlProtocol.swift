//
//  ComputerControlProtocol.swift
//  leanring-buddy
//
//  Protocol definitions for computer control functionality.
//  Enables testability through dependency injection and protocol-based design.
//

import Foundation
import CoreGraphics

// MARK: - Mouse Control Protocol

/// Protocol for mouse control operations
@MainActor
protocol MouseControlProtocol {
    /// Move mouse to specified coordinates
    func moveMouse(to point: CGPoint) async throws

    /// Click at current mouse position
    func click(button: MouseButton) async throws

    /// Click at specified coordinates
    func click(at point: CGPoint, button: MouseButton) async throws

    /// Double-click at specified coordinates
    func doubleClick(at point: CGPoint) async throws

    /// Drag from start to end point
    func drag(from start: CGPoint, to end: CGPoint) async throws

    /// Scroll by specified amount
    func scroll(deltaX: Int32, deltaY: Int32) async throws
}

// MARK: - Keyboard Control Protocol

/// Protocol for keyboard control operations
@MainActor
protocol KeyboardControlProtocol {
    /// Type text at current focus
    func type(_ text: String) async throws

    /// Press a key with optional modifiers
    func pressKey(_ key: KeyCode, modifiers: KeyModifiers) async throws

    /// Press a key combination (e.g., Cmd+C)
    func pressKeyCombination(_ combination: KeyCombination) async throws
}

// MARK: - Application Control Protocol

/// Protocol for application management
@MainActor
protocol ApplicationControlProtocol {
    /// Launch an application by name or bundle ID
    func launchApplication(name: String) async throws -> AppInfo

    /// Switch to (activate) an application
    func switchToApplication(name: String) async throws

    /// Close an application
    func closeApplication(name: String) async throws

    /// List all running applications
    func listRunningApplications() async throws -> [AppInfo]

    /// Get frontmost (active) application
    func getFrontmostApplication() async throws -> AppInfo?
}

// MARK: - Window Control Protocol

/// Protocol for window management
@MainActor
protocol WindowControlProtocol {
    /// List all windows
    func listWindows() async throws -> [WindowInfo]

    /// Focus a specific window
    func focusWindow(id: CGWindowID) async throws

    /// Move window to position
    func moveWindow(id: CGWindowID, to position: CGPoint) async throws

    /// Resize window
    func resizeWindow(id: CGWindowID, to size: CGSize) async throws

    /// Get window at point
    func getWindowAt(point: CGPoint) async throws -> WindowInfo?
}

// MARK: - Supporting Types

/// Mouse button types
enum MouseButton: String, Codable {
    case left
    case right
    case middle

    var cgMouseButton: CGMouseButton {
        switch self {
        case .left: return .left
        case .right: return .right
        case .middle: return .center
        }
    }
}

/// Key modifier flags
struct KeyModifiers: OptionSet, Codable {
    let rawValue: UInt64

    static let command = KeyModifiers(rawValue: CGEventFlags.maskCommand.rawValue)
    static let shift = KeyModifiers(rawValue: CGEventFlags.maskShift.rawValue)
    static let option = KeyModifiers(rawValue: CGEventFlags.maskAlternate.rawValue)
    static let control = KeyModifiers(rawValue: CGEventFlags.maskControl.rawValue)
    static let function = KeyModifiers(rawValue: CGEventFlags.maskSecondaryFn.rawValue)

    var cgEventFlags: CGEventFlags {
        return CGEventFlags(rawValue: rawValue)
    }
}

/// Key codes for special keys
enum KeyCode: UInt16, Codable {
    case returnKey = 36
    case tab = 48
    case escape = 53
    case delete = 51
    case forwardDelete = 117
    case home = 115
    case end = 119
    case pageUp = 116
    case pageDown = 121
    case leftArrow = 123
    case rightArrow = 124
    case downArrow = 125
    case upArrow = 126
    case space = 49

    // Letter keys
    case a = 0
    case c = 8
    case n = 45
    case q = 12
    case s = 1
    case t = 17
    case v = 9
    case w = 13
    case x = 7
    case z = 6
}

/// Pre-defined key combinations
enum KeyCombination: Codable {
    case copy
    case paste
    case cut
    case undo
    case redo
    case selectAll
    case save
    case quit
    case closeWindow
    case newWindow
    case newTab
    case custom(key: KeyCode, modifiers: KeyModifiers)

    var key: KeyCode {
        switch self {
        case .copy: return .c
        case .paste: return .v
        case .cut: return .x
        case .undo: return .z
        case .redo: return .z
        case .selectAll: return .a
        case .save: return .s
        case .quit: return .q
        case .closeWindow: return .w
        case .newWindow: return .n
        case .newTab: return .t
        case .custom(let key, _): return key
        }
    }

    var modifiers: KeyModifiers {
        switch self {
        case .copy, .paste, .cut, .undo, .selectAll, .save, .quit, .closeWindow, .newWindow, .newTab:
            return .command
        case .redo:
            return [.command, .shift]
        case .custom(_, let modifiers):
            return modifiers
        }
    }
}

/// Application information
struct AppInfo: Codable, Equatable {
    let name: String
    let bundleIdentifier: String?
    let processIdentifier: pid_t
    let isActive: Bool
    let isHidden: Bool
}

/// Window information
struct WindowInfo: Codable, Equatable {
    let id: CGWindowID
    let title: String?
    let ownerName: String?
    let ownerPID: pid_t
    let bounds: CGRect
    let layer: Int
    let isOnScreen: Bool
}

// MARK: - Computer Control Errors

/// Errors that can occur during computer control operations
enum ComputerControlError: LocalizedError {
    case permissionDenied(String)
    case applicationNotFound(String)
    case windowNotFound(CGWindowID)
    case invalidCoordinates(CGPoint)
    case operationFailed(String)
    case timeout

    var errorDescription: String? {
        switch self {
        case .permissionDenied(let detail):
            return "Permission denied: \(detail)"
        case .applicationNotFound(let name):
            return "Application not found: \(name)"
        case .windowNotFound(let id):
            return "Window not found: \(id)"
        case .invalidCoordinates(let point):
            return "Invalid coordinates: \(point)"
        case .operationFailed(let detail):
            return "Operation failed: \(detail)"
        case .timeout:
            return "Operation timed out"
        }
    }
}
