//
//  MouseHelper.swift
//  leanring-buddy
//
//  Provides mouse control functionality using CGEvent API.
//  Thread-safe implementation with proper error handling.
//

import Foundation
import CoreGraphics
import AppKit

/// Helper class for mouse control operations
@MainActor
final class MouseHelper: MouseControlProtocol, @unchecked Sendable {

    // MARK: - Properties

    /// Shared instance for convenience
    static let shared = MouseHelper()

    /// Delay between mouse events (in seconds) for natural movement
    private let eventDelay: TimeInterval = 0.01

    /// Maximum coordinate bounds (screen dimensions)
    private var screenBounds: CGRect {
        NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1920, height: 1080)
    }

    // MARK: - Initialization

    init() {}

    // MARK: - MouseControlProtocol Implementation

    func moveMouse(to point: CGPoint) async throws {
        try validateCoordinates(point)
        try checkAccessibilityPermission()

        let moveEvent = CGEvent(mouseEventSource: nil,
                               mouseType: .mouseMoved,
                               mouseCursorPosition: point,
                               mouseButton: .left)

        guard let moveEvent = moveEvent else {
            throw ComputerControlError.operationFailed("Failed to create mouse move event")
        }

        moveEvent.post(tap: .cghidEventTap)

        // Small delay for event processing
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))
    }

    func click(button: MouseButton) async throws {
        try checkAccessibilityPermission()

        let currentPosition = CGEvent(source: nil)?.location ?? .zero
        try await click(at: currentPosition, button: button)
    }

    func click(at point: CGPoint, button: MouseButton) async throws {
        try validateCoordinates(point)
        try checkAccessibilityPermission()

        // Move to position first
        try await moveMouse(to: point)

        // Mouse down
        let mouseDownType: CGEventType
        let mouseUpType: CGEventType

        switch button {
        case .left:
            mouseDownType = .leftMouseDown
            mouseUpType = .leftMouseUp
        case .right:
            mouseDownType = .rightMouseDown
            mouseUpType = .rightMouseUp
        case .middle:
            mouseDownType = .otherMouseDown
            mouseUpType = .otherMouseUp
        }

        // Post mouse down event
        guard let mouseDown = CGEvent(mouseEventSource: nil,
                                     mouseType: mouseDownType,
                                     mouseCursorPosition: point,
                                     mouseButton: button.cgMouseButton) else {
            throw ComputerControlError.operationFailed("Failed to create mouse down event")
        }

        mouseDown.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        // Post mouse up event
        guard let mouseUp = CGEvent(mouseEventSource: nil,
                                   mouseType: mouseUpType,
                                   mouseCursorPosition: point,
                                   mouseButton: button.cgMouseButton) else {
            throw ComputerControlError.operationFailed("Failed to create mouse up event")
        }

        mouseUp.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        print("🖱️ MouseHelper: Clicked \(button.rawValue) button at (\(point.x), \(point.y))")
    }

    func doubleClick(at point: CGPoint) async throws {
        try validateCoordinates(point)
        try checkAccessibilityPermission()

        // Move to position
        try await moveMouse(to: point)

        // Create double-click event
        guard let mouseDown = CGEvent(mouseEventSource: nil,
                                     mouseType: .leftMouseDown,
                                     mouseCursorPosition: point,
                                     mouseButton: .left) else {
            throw ComputerControlError.operationFailed("Failed to create double-click event")
        }

        // Set click count to 2 for double-click
        mouseDown.setIntegerValueField(.mouseEventClickState, value: 2)
        mouseDown.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        guard let mouseUp = CGEvent(mouseEventSource: nil,
                                   mouseType: .leftMouseUp,
                                   mouseCursorPosition: point,
                                   mouseButton: .left) else {
            throw ComputerControlError.operationFailed("Failed to create double-click release event")
        }

        mouseUp.setIntegerValueField(.mouseEventClickState, value: 2)
        mouseUp.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        print("🖱️ MouseHelper: Double-clicked at (\(point.x), \(point.y))")
    }

    func drag(from start: CGPoint, to end: CGPoint) async throws {
        try validateCoordinates(start)
        try validateCoordinates(end)
        try checkAccessibilityPermission()

        // Move to start position
        try await moveMouse(to: start)

        // Mouse down at start
        guard let mouseDown = CGEvent(mouseEventSource: nil,
                                     mouseType: .leftMouseDown,
                                     mouseCursorPosition: start,
                                     mouseButton: .left) else {
            throw ComputerControlError.operationFailed("Failed to create drag start event")
        }

        mouseDown.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 2 * 1_000_000_000))

        // Interpolate points for smooth dragging
        let steps = 10
        let deltaX = (end.x - start.x) / CGFloat(steps)
        let deltaY = (end.y - start.y) / CGFloat(steps)

        for i in 1...steps {
            let intermediatePoint = CGPoint(
                x: start.x + deltaX * CGFloat(i),
                y: start.y + deltaY * CGFloat(i)
            )

            guard let dragEvent = CGEvent(mouseEventSource: nil,
                                         mouseType: .leftMouseDragged,
                                         mouseCursorPosition: intermediatePoint,
                                         mouseButton: .left) else {
                throw ComputerControlError.operationFailed("Failed to create drag event")
            }

            dragEvent.post(tap: .cghidEventTap)
            try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))
        }

        // Mouse up at end
        guard let mouseUp = CGEvent(mouseEventSource: nil,
                                   mouseType: .leftMouseUp,
                                   mouseCursorPosition: end,
                                   mouseButton: .left) else {
            throw ComputerControlError.operationFailed("Failed to create drag end event")
        }

        mouseUp.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        print("🖱️ MouseHelper: Dragged from (\(start.x), \(start.y)) to (\(end.x), \(end.y))")
    }

    func scroll(deltaX: Int32, deltaY: Int32) async throws {
        try checkAccessibilityPermission()

        // Create scroll event
        guard let scrollEvent = CGEvent(scrollWheelEvent2Source: nil,
                                       units: .pixel,
                                       wheelCount: 2,
                                       wheel1: deltaY,
                                       wheel2: deltaX,
                                       wheel3: 0) else {
            throw ComputerControlError.operationFailed("Failed to create scroll event")
        }

        scrollEvent.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        print("🖱️ MouseHelper: Scrolled deltaX=\(deltaX), deltaY=\(deltaY)")
    }

    // MARK: - Helper Methods

    /// Validate that coordinates are within screen bounds
    private func validateCoordinates(_ point: CGPoint) throws {
        guard point.x >= 0 && point.y >= 0 &&
              point.x <= screenBounds.width &&
              point.y <= screenBounds.height else {
            throw ComputerControlError.invalidCoordinates(point)
        }
    }

    /// Check if accessibility permission is granted
    private func checkAccessibilityPermission() throws {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        let trusted = AXIsProcessTrustedWithOptions(options as CFDictionary)

        guard trusted else {
            throw ComputerControlError.permissionDenied("Accessibility permission required for mouse control")
        }
    }
}
