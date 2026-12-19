//
//  KeyboardHelper.swift
//  leanring-buddy
//
//  Provides keyboard control functionality using CGEvent API.
//  Supports text typing and keyboard shortcuts.
//

import Foundation
import CoreGraphics
import Carbon

/// Helper class for keyboard control operations
@MainActor
final class KeyboardHelper: KeyboardControlProtocol, @unchecked Sendable {

    // MARK: - Properties

    /// Shared instance for convenience
    static let shared = KeyboardHelper()

    /// Delay between key events (in seconds)
    private let eventDelay: TimeInterval = 0.01

    /// Delay between characters when typing (in seconds)
    private let typingDelay: TimeInterval = 0.05

    // MARK: - Initialization

    init() {}

    // MARK: - KeyboardControlProtocol Implementation

    func type(_ text: String) async throws {
        try checkAccessibilityPermission()

        // Type each character individually
        for character in text {
            try await typeCharacter(character)
        }

        print("⌨️ KeyboardHelper: Typed \(text.count) characters")
    }

    func pressKey(_ key: KeyCode, modifiers: KeyModifiers) async throws {
        try checkAccessibilityPermission()

        // Create key down event
        guard let keyDown = CGEvent(keyboardEventSource: nil,
                                   virtualKey: key.rawValue,
                                   keyDown: true) else {
            throw ComputerControlError.operationFailed("Failed to create key down event")
        }

        // Apply modifiers
        if !modifiers.isEmpty {
            keyDown.flags = modifiers.cgEventFlags
        }

        keyDown.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        // Create key up event
        guard let keyUp = CGEvent(keyboardEventSource: nil,
                                 virtualKey: key.rawValue,
                                 keyDown: false) else {
            throw ComputerControlError.operationFailed("Failed to create key up event")
        }

        if !modifiers.isEmpty {
            keyUp.flags = modifiers.cgEventFlags
        }

        keyUp.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))

        print("⌨️ KeyboardHelper: Pressed key \(key.rawValue) with modifiers")
    }

    func pressKeyCombination(_ combination: KeyCombination) async throws {
        try checkAccessibilityPermission()

        let key = combination.key
        let modifiers = combination.modifiers

        // Press modifier keys down
        if modifiers.contains(.command) {
            try await pressModifierDown(.command)
        }
        if modifiers.contains(.shift) {
            try await pressModifierDown(.shift)
        }
        if modifiers.contains(.option) {
            try await pressModifierDown(.option)
        }
        if modifiers.contains(.control) {
            try await pressModifierDown(.control)
        }

        // Press the main key
        try await pressKey(key, modifiers: modifiers)

        // Release modifier keys
        if modifiers.contains(.control) {
            try await pressModifierUp(.control)
        }
        if modifiers.contains(.option) {
            try await pressModifierUp(.option)
        }
        if modifiers.contains(.shift) {
            try await pressModifierUp(.shift)
        }
        if modifiers.contains(.command) {
            try await pressModifierUp(.command)
        }

        print("⌨️ KeyboardHelper: Pressed combination \(combination)")
    }

    // MARK: - Private Helper Methods

    /// Type a single character
    private func typeCharacter(_ character: Character) async throws {
        let string = String(character)

        // Handle special characters
        if character == "\n" {
            try await pressKey(.returnKey, modifiers: [])
            return
        } else if character == "\t" {
            try await pressKey(.tab, modifiers: [])
            return
        }

        // Create keyboard event with the character
        guard let keyDown = CGEvent(keyboardEventSource: nil,
                                   virtualKey: 0,
                                   keyDown: true) else {
            throw ComputerControlError.operationFailed("Failed to create character event")
        }

        // Set the Unicode string
        let unicodeString = string.utf16
        keyDown.keyboardSetUnicodeString(stringLength: unicodeString.count,
                                        unicodeString: Array(unicodeString))
        keyDown.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(typingDelay * 1_000_000_000))

        // Key up event
        guard let keyUp = CGEvent(keyboardEventSource: nil,
                                 virtualKey: 0,
                                 keyDown: false) else {
            throw ComputerControlError.operationFailed("Failed to create character release event")
        }

        keyUp.keyboardSetUnicodeString(stringLength: unicodeString.count,
                                      unicodeString: Array(unicodeString))
        keyUp.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))
    }

    /// Press a modifier key down
    private func pressModifierDown(_ modifier: KeyModifiers) async throws {
        let keyCode = getModifierKeyCode(modifier)

        guard let keyDown = CGEvent(keyboardEventSource: nil,
                                   virtualKey: keyCode,
                                   keyDown: true) else {
            throw ComputerControlError.operationFailed("Failed to create modifier down event")
        }

        keyDown.flags = modifier.cgEventFlags
        keyDown.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))
    }

    /// Release a modifier key
    private func pressModifierUp(_ modifier: KeyModifiers) async throws {
        let keyCode = getModifierKeyCode(modifier)

        guard let keyUp = CGEvent(keyboardEventSource: nil,
                                 virtualKey: keyCode,
                                 keyDown: false) else {
            throw ComputerControlError.operationFailed("Failed to create modifier up event")
        }

        keyUp.post(tap: .cghidEventTap)
        try await Task.sleep(nanoseconds: UInt64(eventDelay * 1_000_000_000))
    }

    /// Get virtual key code for modifier
    private func getModifierKeyCode(_ modifier: KeyModifiers) -> CGKeyCode {
        switch modifier {
        case .command: return 55  // Left Command
        case .shift: return 56    // Left Shift
        case .option: return 58   // Left Option
        case .control: return 59  // Left Control
        default: return 0
        }
    }

    /// Check if accessibility permission is granted
    private func checkAccessibilityPermission() throws {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        let trusted = AXIsProcessTrustedWithOptions(options as CFDictionary)

        guard trusted else {
            throw ComputerControlError.permissionDenied("Accessibility permission required for keyboard control")
        }
    }
}
