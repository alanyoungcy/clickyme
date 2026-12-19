//
//  NavigableSettingsView.swift
//  leanring-buddy
//
//  OpenSky-style settings with list navigation
//

import SwiftUI

struct NavigableSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = SettingsViewModel()
    @ObservedObject private var notchManager = NotchManager.shared

    var body: some View {
        NavigationStack {
            List {
                // Your AI
                NavigationLink(destination: AISettingsView(viewModel: viewModel)) {
                    SettingsRow(
                        icon: "brain.head.profile",
                        title: "Your AI",
                        currentValue: currentAIValue
                    )
                }

                // Voice
                NavigationLink(destination: VoiceSettingsView()) {
                    SettingsRow(
                        icon: "mic.fill",
                        title: "Voice",
                        currentValue: "ElevenLabs, Cantonese"
                    )
                }

                // Computer Control
                NavigationLink(destination: ComputerControlSettingsView()) {
                    SettingsRow(
                        icon: "computermouse.fill",
                        title: "Computer Control",
                        currentValue: "19 tools available"
                    )
                }

                // Shortcut
                NavigationLink(destination: ShortcutSettingsView()) {
                    SettingsRow(
                        icon: "keyboard",
                        title: "Shortcut",
                        currentValue: "⌃⌥ Space"
                    )
                }

                // About
                NavigationLink(destination: AboutView()) {
                    SettingsRow(
                        icon: "info.circle",
                        title: "About",
                        currentValue: "Version 1.0"
                    )
                }
            }
            .listStyle(.inset)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .frame(width: 600, height: 550)
    }

    private var currentAIValue: String {
        if viewModel.baseURL.contains("openai") {
            return "OpenAI, \(viewModel.model)"
        } else if viewModel.baseURL.contains("anthropic") {
            return "Anthropic, \(viewModel.model)"
        } else {
            return viewModel.model
        }
    }
}

// MARK: - Settings Row Component

struct SettingsRow: View {
    let icon: String
    let title: String
    let currentValue: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(.blue)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.primary)

                Text(currentValue)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }
}
