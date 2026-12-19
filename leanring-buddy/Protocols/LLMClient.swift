//
//  LLMClient.swift
//  leanring-buddy
//
//  Protocol abstraction for LLM clients (Claude, OpenAI-compatible, APIYI Qwen, etc.)
//

import Foundation

/// Protocol for LLM clients that support chat completions with optional vision
protocol LLMClient {
    /// Send a message to the LLM and get a streaming response
    /// - Parameters:
    ///   - messages: Conversation history
    ///   - includeImages: Optional images to include (for vision models)
    ///   - stream: Whether to stream the response
    ///   - tools: Optional tools the LLM can call
    /// - Returns: AsyncThrowingStream of response text chunks
    func sendMessage(
        messages: [LLMMessage],
        includeImages: [ImageData]?,
        stream: Bool,
        tools: [[String: Any]]?
    ) async throws -> AsyncThrowingStream<String, Error>
}

/// Message structure for LLM conversations
struct LLMMessage {
    let role: String // "system", "user", "assistant", "tool"
    let content: String
    var name: String? = nil // Optional: tool name for tool messages
    var toolCallId: String? = nil // Optional: tool call ID for tool results

    init(role: String, content: String, name: String? = nil, toolCallId: String? = nil) {
        self.role = role
        self.content = content
        self.name = name
        self.toolCallId = toolCallId
    }
}

/// Image data for vision-capable models
struct ImageData {
    let data: Data
    let mimeType: String

    var base64String: String {
        data.base64EncodedString()
    }

    var dataURI: String {
        "data:\(mimeType);base64,\(base64String)"
    }
}

/// Helper to build language-aware system prompts
struct SystemPromptBuilder {
    static func build(for language: AppLanguage) -> String {
        let basePrompt = """
        You are Clicky, a helpful AI companion that lives in the macOS menu bar.
        You can see the user's screen and help them with tasks.

        When you reference UI elements on screen, use this format: [POINT:x,y:label:screenN]
        - x,y: coordinates of the element
        - label: brief description of what you're pointing to
        - screenN: screen number (screen0, screen1, etc.)

        Example: "Click the [POINT:450,120:Submit button:screen0] to continue."

        Be concise and helpful. The user is interacting via voice.
        """

        let languageInstruction: String
        switch language {
        case .english:
            languageInstruction = "Respond in English."
        case .cantonese:
            languageInstruction = "請用廣東話回覆。Use Cantonese for all responses."
        case .mandarin:
            languageInstruction = "请用普通话回复。Use Mandarin Chinese for all responses."
        }

        return basePrompt + "\n\n" + languageInstruction
    }
}
