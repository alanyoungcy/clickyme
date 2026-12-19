//
//  NotchDetector.swift
//  leanring-buddy
//
//  Detects if the Mac has a notch and provides notch area dimensions
//

import AppKit

struct NotchDetector {

    /// Detects if the current Mac has a notch
    static func hasNotch() -> Bool {
        guard let screen = NSScreen.main else { return false }

        // Macs with notch have safeAreaInsets.top > 0
        if #available(macOS 12.0, *) {
            return screen.safeAreaInsets.top > 0
        }

        return false
    }

    /// Returns the notch area frame (where the notch is located)
    static func notchFrame() -> CGRect? {
        guard let screen = NSScreen.main, hasNotch() else { return nil }

        if #available(macOS 12.0, *) {
            let topInset = screen.safeAreaInsets.top
            let screenFrame = screen.frame

            // Notch is centered at the top of the screen
            // Approximate width based on MacBook Pro models
            let notchWidth: CGFloat = 200 // Approximate notch width
            let notchX = (screenFrame.width - notchWidth) / 2

            return CGRect(
                x: notchX,
                y: screenFrame.height - topInset,
                width: notchWidth,
                height: topInset
            )
        }

        return nil
    }

    /// Returns the available area around the notch (Dynamic Island size)
    static func notchAreaFrame() -> CGRect? {
        guard let screen = NSScreen.main, hasNotch() else { return nil }

        if #available(macOS 12.0, *) {
            let topInset = screen.safeAreaInsets.top
            let screenFrame = screen.frame

            // Dynamic Island-like dimensions
            // Slightly wider than the notch for the UI
            let width: CGFloat = 250
            let height: CGFloat = topInset
            let x = (screenFrame.width - width) / 2
            let y = screenFrame.height - height

            return CGRect(x: x, y: y, width: width, height: height)
        }

        return nil
    }
}
