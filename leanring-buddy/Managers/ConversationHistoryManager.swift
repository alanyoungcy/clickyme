//
//  ConversationHistoryManager.swift
//  leanring-buddy
//
//  Manages conversation history persistence and retrieval
//

import Foundation
import Combine

@MainActor
class ConversationHistoryManager: ObservableObject {
    static let shared = ConversationHistoryManager()

    @Published private(set) var conversations: [Conversation] = []
    @Published var currentConversation: Conversation?

    private let fileManager = FileManager.default
    private let maxConversations = 100
    private let conversationsDirectory: URL

    init() {
        // Create conversations directory in Application Support
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDirectory = appSupport.appendingPathComponent("com.yourcompany.leanring-buddy", isDirectory: true)
        conversationsDirectory = appDirectory.appendingPathComponent("Conversations", isDirectory: true)

        // Create directory if needed
        try? fileManager.createDirectory(at: conversationsDirectory, withIntermediateDirectories: true)

        // Load conversations
        loadConversations()
    }

    // MARK: - Current Conversation Management

    func startNewConversation() {
        let conversation = Conversation()
        currentConversation = conversation
        conversations.insert(conversation, at: 0)
        saveConversation(conversation)
    }

    func addMessage(to conversation: Conversation, role: MessageRole, content: String, hadScreenshot: Bool = false, usedTools: [String]? = nil) {
        guard let index = conversations.firstIndex(where: { $0.id == conversation.id }) else { return }

        let message = ConversationMessage(
            role: role,
            content: content,
            hadScreenshot: hadScreenshot,
            usedTools: usedTools
        )

        conversations[index].addMessage(message)

        if currentConversation?.id == conversation.id {
            currentConversation = conversations[index]
        }

        saveConversation(conversations[index])
    }

    func addMessageToCurrentConversation(role: MessageRole, content: String, hadScreenshot: Bool = false, usedTools: [String]? = nil) {
        if currentConversation == nil {
            startNewConversation()
        }

        guard let current = currentConversation else { return }
        addMessage(to: current, role: role, content: content, hadScreenshot: hadScreenshot, usedTools: usedTools)
    }

    func resumeConversation(_ conversation: Conversation) {
        currentConversation = conversation
    }

    // MARK: - Persistence

    private func loadConversations() {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: conversationsDirectory,
            includingPropertiesForKeys: [.creationDateKey],
            options: .skipsHiddenFiles
        ) else { return }

        let loadedConversations = urls.compactMap { url -> Conversation? in
            guard let data = try? Data(contentsOf: url),
                  let conversation = try? JSONDecoder().decode(Conversation.self, from: data) else {
                return nil
            }
            return conversation
        }

        // Sort by most recent first
        conversations = loadedConversations.sorted { $0.updatedAt > $1.updatedAt }

        // Prune old conversations
        pruneOldConversations()
    }

    private func saveConversation(_ conversation: Conversation) {
        let filename = "\(conversation.id.uuidString).json"
        let fileURL = conversationsDirectory.appendingPathComponent(filename)

        guard let data = try? JSONEncoder().encode(conversation) else { return }
        try? data.write(to: fileURL)
    }

    func deleteConversation(_ conversation: Conversation) {
        // Remove from array
        conversations.removeAll { $0.id == conversation.id }

        // Delete file
        let filename = "\(conversation.id.uuidString).json"
        let fileURL = conversationsDirectory.appendingPathComponent(filename)
        try? fileManager.removeItem(at: fileURL)

        // Clear current if it was deleted
        if currentConversation?.id == conversation.id {
            currentConversation = nil
        }
    }

    func deleteAllConversations() {
        conversations.forEach { deleteConversation($0) }
    }

    private func pruneOldConversations() {
        // Keep only most recent conversations
        if conversations.count > maxConversations {
            let toDelete = conversations[maxConversations...]
            toDelete.forEach { deleteConversation($0) }
        }
    }

    // MARK: - Search

    func searchConversations(query: String) -> [Conversation] {
        guard !query.isEmpty else { return conversations }

        let lowercaseQuery = query.lowercased()
        return conversations.filter { conversation in
            // Search in title
            if conversation.title.lowercased().contains(lowercaseQuery) {
                return true
            }

            // Search in messages
            return conversation.messages.contains { message in
                message.content.lowercased().contains(lowercaseQuery)
            }
        }
    }

    // MARK: - Export

    func exportConversation(_ conversation: Conversation) -> String {
        var export = "# \(conversation.title)\n\n"
        export += "Created: \(conversation.createdAt.formatted())\n"
        export += "Updated: \(conversation.updatedAt.formatted())\n\n"
        export += "---\n\n"

        for message in conversation.messages {
            let roleIcon = message.role == .user ? "👤" : "🤖"
            export += "\(roleIcon) **\(message.role.rawValue.capitalized)** (\(message.timestamp.formatted(date: .omitted, time: .shortened)))\n\n"
            export += "\(message.content)\n\n"

            if let tools = message.usedTools, !tools.isEmpty {
                export += "*Tools used: \(tools.joined(separator: ", "))*\n\n"
            }

            export += "---\n\n"
        }

        return export
    }
}
