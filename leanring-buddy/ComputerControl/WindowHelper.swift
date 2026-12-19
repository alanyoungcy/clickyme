//
//  WindowHelper.swift
//  leanring-buddy
//
//  Provides window management functionality using CGWindowList API.
//  Handles window enumeration, focusing, and positioning.
//

import Foundation
import CoreGraphics
import AppKit

/// Helper class for window control operations
@MainActor
final class WindowHelper: WindowControlProtocol, @unchecked Sendable {

    // MARK: - Properties

    /// Shared instance for convenience
    static let shared = WindowHelper()

    // MARK: - Initialization

    init() {}

    // MARK: - WindowControlProtocol Implementation

    func listWindows() async throws -> [WindowInfo] {
        guard let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            throw ComputerControlError.operationFailed("Failed to get window list")
        }

        var windows: [WindowInfo] = []

        for windowDict in windowList {
            guard let windowID = windowDict[kCGWindowNumber as String] as? CGWindowID,
                  let ownerPID = windowDict[kCGWindowOwnerPID as String] as? pid_t,
                  let boundsDict = windowDict[kCGWindowBounds as String] as? [String: CGFloat],
                  let layer = windowDict[kCGWindowLayer as String] as? Int else {
                continue
            }

            let title = windowDict[kCGWindowName as String] as? String
            let ownerName = windowDict[kCGWindowOwnerName as String] as? String
            let isOnScreen = windowDict[kCGWindowIsOnscreen as String] as? Bool ?? false

            let bounds = CGRect(
                x: boundsDict["X"] ?? 0,
                y: boundsDict["Y"] ?? 0,
                width: boundsDict["Width"] ?? 0,
                height: boundsDict["Height"] ?? 0
            )

            let windowInfo = WindowInfo(
                id: windowID,
                title: title,
                ownerName: ownerName,
                ownerPID: ownerPID,
                bounds: bounds,
                layer: layer,
                isOnScreen: isOnScreen
            )

            windows.append(windowInfo)
        }

        print("🪟 WindowHelper: Listed \(windows.count) windows")
        return windows
    }

    func focusWindow(id: CGWindowID) async throws {
        // Get window info to find the owner PID
        guard let windowList = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
            throw ComputerControlError.operationFailed("Failed to get window list")
        }

        guard let windowDict = windowList.first(where: { dict in
            (dict[kCGWindowNumber as String] as? CGWindowID) == id
        }),
        let ownerPID = windowDict[kCGWindowOwnerPID as String] as? pid_t else {
            throw ComputerControlError.windowNotFound(id)
        }

        // Get the NSRunningApplication for this PID
        guard let app = NSRunningApplication(processIdentifier: ownerPID) else {
            throw ComputerControlError.operationFailed("Application not found for window \(id)")
        }

        // Activate the application
        let activated = app.activate(options: .activateIgnoringOtherApps)
        guard activated else {
            throw ComputerControlError.operationFailed("Failed to activate application for window \(id)")
        }

        // Use Accessibility API to focus the specific window
        try await focusWindowUsingAccessibility(windowID: id, pid: ownerPID)

        print("🎯 WindowHelper: Focused window \(id)")
    }

    func moveWindow(id: CGWindowID, to position: CGPoint) async throws {
        // Get window owner PID
        guard let ownerPID = try await getWindowOwnerPID(id: id) else {
            throw ComputerControlError.windowNotFound(id)
        }

        // Use Accessibility API to move window
        let appElement = AXUIElementCreateApplication(ownerPID)

        var windowsValue: CFTypeRef?
        let windowsResult = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue)

        guard windowsResult == .success,
              let windows = windowsValue as? [AXUIElement],
              !windows.isEmpty else {
            throw ComputerControlError.operationFailed("Failed to access window for moving")
        }

        // Find the window (usually first one is frontmost)
        guard let window = windows.first else {
            throw ComputerControlError.windowNotFound(id)
        }

        // Set position
        var positionValue = position
        let positionRef = AXValueCreate(.cgPoint, &positionValue)!

        let setResult = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionRef)

        guard setResult == .success else {
            throw ComputerControlError.operationFailed("Failed to move window: AX error \(setResult.rawValue)")
        }

        print("📍 WindowHelper: Moved window \(id) to (\(position.x), \(position.y))")
    }

    func resizeWindow(id: CGWindowID, to size: CGSize) async throws {
        // Get window owner PID
        guard let ownerPID = try await getWindowOwnerPID(id: id) else {
            throw ComputerControlError.windowNotFound(id)
        }

        // Use Accessibility API to resize window
        let appElement = AXUIElementCreateApplication(ownerPID)

        var windowsValue: CFTypeRef?
        let windowsResult = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue)

        guard windowsResult == .success,
              let windows = windowsValue as? [AXUIElement],
              !windows.isEmpty else {
            throw ComputerControlError.operationFailed("Failed to access window for resizing")
        }

        guard let window = windows.first else {
            throw ComputerControlError.windowNotFound(id)
        }

        // Set size
        var sizeValue = size
        let sizeRef = AXValueCreate(.cgSize, &sizeValue)!

        let setResult = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeRef)

        guard setResult == .success else {
            throw ComputerControlError.operationFailed("Failed to resize window: AX error \(setResult.rawValue)")
        }

        print("📏 WindowHelper: Resized window \(id) to \(size.width)x\(size.height)")
    }

    func getWindowAt(point: CGPoint) async throws -> WindowInfo? {
        let windows = try await listWindows()

        // Find window that contains the point
        // Windows are ordered front-to-back, so return first match
        return windows.first { window in
            window.bounds.contains(point)
        }
    }

    // MARK: - Private Helper Methods

    /// Get window owner PID
    private func getWindowOwnerPID(id: CGWindowID) async throws -> pid_t? {
        guard let windowList = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        guard let windowDict = windowList.first(where: { dict in
            (dict[kCGWindowNumber as String] as? CGWindowID) == id
        }),
        let ownerPID = windowDict[kCGWindowOwnerPID as String] as? pid_t else {
            return nil
        }

        return ownerPID
    }

    /// Focus window using Accessibility API
    private func focusWindowUsingAccessibility(windowID: CGWindowID, pid: pid_t) async throws {
        let appElement = AXUIElementCreateApplication(pid)

        // Get windows
        var windowsValue: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue)

        guard result == .success,
              let windows = windowsValue as? [AXUIElement],
              !windows.isEmpty else {
            // If we can't access via AX, just activating the app is enough
            return
        }

        // Set the first window as main window (frontmost)
        if let mainWindow = windows.first {
            AXUIElementSetAttributeValue(appElement, kAXMainWindowAttribute as CFString, mainWindow)
        }
    }
}
