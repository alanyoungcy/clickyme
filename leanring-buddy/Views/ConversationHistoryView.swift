//
//  ConversationHistoryView.swift
//  leanring-buddy
//
//  UI for viewing and managing conversation history
//

import SwiftUI
import AppKit

struct ConversationHistoryView: View {
    @ObservedObject var historyManager = ConversationHistoryManager.shared
    @State private var searchQuery: String = ""
    @State private var selectedConversation: Conversation?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView

            Divider()
                .background(DS.Colors.borderSubtle)

            // Search bar
            searchBar
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            Divider()
                .background(DS.Colors.borderSubtle)

            // Conversation list
            if filteredConversations.isEmpty {
                emptyState
            } else {
                conversationList
            }
        }
        .frame(width: 320)
        .background(Color.black.opacity(0.95))
    }

    // MARK: - Header

    private var headerView: some View {
        HStack {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textSecondary)
            }
            .buttonStyle(.plain)
            .pointerCursor()

            Spacer()

            Text("History")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(DS.Colors.textPrimary)

            Spacer()

            Button(action: { clearAllHistory() }) {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundColor(DS.Colors.textTertiary)
            }
            .buttonStyle(.plain)
            .pointerCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundColor(DS.Colors.textTertiary)

            TextField("Search conversations...", text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundColor(DS.Colors.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - Conversation List

    private var conversationList: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(filteredConversations) { conversation in
                    conversationRow(conversation)
                }
            }
            .padding(16)
        }
    }

    private func conversationRow(_ conversation: Conversation) -> some View {
        Button(action: {
            resumeConversation(conversation)
        }) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(conversation.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(DS.Colors.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 4) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 9))
                            .foregroundColor(DS.Colors.textTertiary)

                        Text("\(conversation.messages.count) messages")
                            .font(.system(size: 10))
                            .foregroundColor(DS.Colors.textTertiary)

                        Text("•")
                            .font(.system(size: 10))
                            .foregroundColor(DS.Colors.textTertiary)

                        Text(timeAgo(conversation.updatedAt))
                            .font(.system(size: 10))
                            .foregroundColor(DS.Colors.textTertiary)
                    }
                }

                Spacer()

                Menu {
                    Button("Resume", action: {
                        resumeConversation(conversation)
                    })

                    Button("Export", action: {
                        exportConversation(conversation)
                    })

                    Divider()

                    Button("Delete", role: .destructive, action: {
                        deleteConversation(conversation)
                    })
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textTertiary)
                        .frame(width: 24, height: 24)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.white.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .pointerCursor()
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 48))
                .foregroundColor(DS.Colors.textTertiary.opacity(0.5))

            VStack(spacing: 4) {
                Text(searchQuery.isEmpty ? "No conversations yet" : "No results")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DS.Colors.textSecondary)

                Text(searchQuery.isEmpty ? "Start chatting with Clicky!" : "Try a different search")
                    .font(.system(size: 12))
                    .foregroundColor(DS.Colors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Computed Properties

    private var filteredConversations: [Conversation] {
        if searchQuery.isEmpty {
            return historyManager.conversations
        }
        return historyManager.searchConversations(query: searchQuery)
    }

    // MARK: - Actions

    private func resumeConversation(_ conversation: Conversation) {
        historyManager.resumeConversation(conversation)
        dismiss()
    }

    private func deleteConversation(_ conversation: Conversation) {
        historyManager.deleteConversation(conversation)
    }

    private func clearAllHistory() {
        historyManager.deleteAllConversations()
    }

    private func exportConversation(_ conversation: Conversation) {
        let markdown = historyManager.exportConversation(conversation)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(markdown, forType: .string)
    }

    // MARK: - Helpers

    private func timeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        let minutes = Int(interval / 60)
        let hours = Int(interval / 3600)
        let days = Int(interval / 86400)

        if minutes < 1 {
            return "just now"
        } else if minutes < 60 {
            return "\(minutes)m ago"
        } else if hours < 24 {
            return "\(hours)h ago"
        } else if days < 7 {
            return "\(days)d ago"
        } else {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            return formatter.string(from: date)
        }
    }
}
