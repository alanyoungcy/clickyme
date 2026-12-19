//
//  NotchWindow.swift
//  leanring-buddy
//
//  Window that lives in the MacBook notch area (Dynamic Island style)
//

import SwiftUI
import AppKit

class NotchWindow: NSWindow {

    init() {
        // Position in notch area
        let frame = NotchDetector.notchAreaFrame() ?? CGRect(x: 0, y: 0, width: 250, height: 36)

        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        // Window configuration
        self.isOpaque = false
        self.backgroundColor = .clear
        self.level = .statusBar + 1 // Above status bar, in notch area
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        self.isMovableByWindowBackground = false
        self.hasShadow = false

        // Set content view
        self.contentView = NSHostingView(rootView: NotchView())
    }
}

// MARK: - Notch View

struct NotchView: View {
    @State private var isExpanded = false

    var body: some View {
        VStack {
            if isExpanded {
                Text("Expanded View")
                    .foregroundColor(.white)
            } else {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)

                    Text("Clicky")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.8))
                .cornerRadius(20)
            }
        }
        .onTapGesture {
            isExpanded.toggle()
        }
    }
}
