//
//  ConversationModels.swift
//  leanring-buddy
//
//  Data models for conversation history and messages
//

import Foundation

// MARK: - Conversation

struct Conversation: Codable, Identifiable {
    let id: UUID
    var messages: [ConversationMessage]
    let createdAt: Date
    var updatedAt: Date
    var title: String // Auto-generated from first user message

    init(id: UUID = UUID(), messages: [ConversationMessage] = [], title: String = "New Conversation") {
        self.id = id
        self.messages = messages
        self.createdAt = Date()
        self.updatedAt = Date()
        self.title = title
    }

    mutating func addMessage(_ message: ConversationMessage) {
        messages.append(message)
        updatedAt = Date()

        // Auto-generate title from first user message
        if title == "New Conversation", case .user = message.role {
            title = String(message.content.prefix(50))
        }
    }
}

// MARK: - Message

struct ConversationMessage: Codable, Identifiable {
    let id: UUID
    let role: MessageRole
    let content: String
    let timestamp: Date
    let hadScreenshot: Bool // Whether screenshot was included
    let usedTools: [String]? // Tools that were called for this message

    init(
        id: UUID = UUID(),
        role: MessageRole,
        content: String,
        timestamp: Date = Date(),
        hadScreenshot: Bool = false,
        usedTools: [String]? = nil
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
        self.hadScreenshot = hadScreenshot
        self.usedTools = usedTools
    }
}

// MARK: - Message Role

enum MessageRole: String, Codable {
    case user
    case assistant
    case system
}

// MARK: - Input Method

enum InputMethod {
    case voice
    case text
}
