//
//  CompanionManager+TextInput.swift
//  leanring-buddy
//
//  Extension to handle text input (non-voice) commands
//

import Foundation

extension CompanionManager {

    /// Process text input from the user (same pipeline as voice)
    @MainActor
    func handleTextInput(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        print("📝 Text input received: \(text)")

        // DON'T save here - let sendTranscriptToClaudeWithScreenshot save it
        // to avoid duplication

        // Use the same processing pipeline as voice
        sendTranscriptToClaudeWithScreenshot(transcript: text)
    }
}
