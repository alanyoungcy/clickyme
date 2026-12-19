//
//  AISettingsView.swift
//  leanring-buddy
//
//  OpenSky-style AI provider and model selection
//

import SwiftUI

struct AISettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var detectedProvider: AIProvider?
    @FocusState private var isAPIKeyFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                // Header
                headerSection

                // API Key Entry
                apiKeySection

                // Trust Signal
                trustSignal

                // Provider Badges
                providerBadges

                // Detected Provider
                if let provider = detectedProvider {
                    detectedProviderSection(provider)
                }

                // Model Selection
                if detectedProvider != nil {
                    modelSelectionSection
                }

                // Test Connection
                if !viewModel.apiKey.isEmpty {
                    testSection
                }
            }
            .padding(24)
        }
        .navigationTitle("Your AI")
        .onChange(of: viewModel.apiKey) { newValue in
            detectProvider(from: newValue)
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Paste your API key")
                .font(.system(size: 28, weight: .bold))

            Text("Clicky works out who it's from and suggests a model. You'll find more in advanced settings.")
                .font(.system(size: 15))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - API Key Entry

    private var apiKeySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if viewModel.showAPIKey {
                TextField("Paste a key", text: $viewModel.apiKey)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, design: .monospaced))
                    .padding(16)
                    .background(Color(nsColor: .textBackgroundColor))
                    .cornerRadius(12)
                    .focused($isAPIKeyFocused)
            } else {
                SecureField("Paste a key", text: $viewModel.apiKey)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, design: .monospaced))
                    .padding(16)
                    .background(Color(nsColor: .textBackgroundColor))
                    .cornerRadius(12)
                    .focused($isAPIKeyFocused)
            }

            Button(action: { viewModel.showAPIKey.toggle() }) {
                Text(viewModel.showAPIKey ? "Hide key" : "Show key")
                    .font(.system(size: 13))
                    .foregroundColor(.blue)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Trust Signal

    private var trustSignal: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 12))
                .foregroundColor(.secondary)

            Text("Stored securely in Keychain. Only ever sent to the service it belongs to, never to us.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Provider Badges

    private var providerBadges: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Works with keys from")
                .font(.system(size: 13))
                .foregroundColor(.secondary)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ProviderBadge(name: "OpenAI", isDetected: detectedProvider == .openai)
                ProviderBadge(name: "Anthropic", isDetected: detectedProvider == .anthropic)
                ProviderBadge(name: "OpenRouter", isDetected: detectedProvider == .openrouter)
                ProviderBadge(name: "Google", isDetected: detectedProvider == .google)
                ProviderBadge(name: "DeepSeek", isDetected: detectedProvider == .deepseek)
                ProviderBadge(name: "Custom", isDetected: detectedProvider == .custom)
            }
        }
    }

    // MARK: - Detected Provider

    private func detectedProviderSection(_ provider: AIProvider) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20))
                .foregroundColor(.green)

            Text(provider.displayName)
                .font(.system(size: 15, weight: .medium))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.green.opacity(0.1))
        .cornerRadius(12)
    }

    // MARK: - Model Selection

    private var modelSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose a model")
                .font(.system(size: 20, weight: .semibold))

            ForEach(suggestedModels, id: \.name) { model in
                ModelRow(
                    model: model,
                    isSelected: viewModel.model == model.name,
                    action: {
                        viewModel.model = model.name
                    }
                )
            }
        }
    }

    // MARK: - Test Section

    private var testSection: some View {
        VStack(spacing: 12) {
            Button(action: {
                Task {
                    await viewModel.testConnection()
                }
            }) {
                HStack {
                    if viewModel.isTesting {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Text("Test Connection")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isTesting)

            if let testResult = viewModel.testResult {
                HStack(spacing: 8) {
                    Image(systemName: testResult.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(testResult.success ? .green : .red)

                    Text(testResult.success ? "Connection successful!" : "Connection failed")
                        .font(.system(size: 13))
                }
            }
        }
    }

    // MARK: - Helpers

    private var suggestedModels: [ModelInfo] {
        guard let provider = detectedProvider else { return [] }
        return ModelInfo.modelsFor(provider: provider)
    }

    private func detectProvider(from key: String) {
        if key.starts(with: "sk-") {
            detectedProvider = .openai
            viewModel.baseURL = "https://api.openai.com/v1"
        } else if key.starts(with: "sk-ant-") {
            detectedProvider = .anthropic
            viewModel.baseURL = "https://api.anthropic.com/v1"
        } else if key.starts(with: "sk-or-") {
            detectedProvider = .openrouter
            viewModel.baseURL = "https://openrouter.ai/api/v1"
        } else if !key.isEmpty {
            detectedProvider = .custom
        } else {
            detectedProvider = nil
        }
    }
}

// MARK: - Supporting Types

enum AIProvider {
    case openai, anthropic, openrouter, google, deepseek, custom

    var displayName: String {
        switch self {
        case .openai: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .openrouter: return "OpenRouter"
        case .google: return "Google"
        case .deepseek: return "DeepSeek"
        case .custom: return "Custom Server"
        }
    }
}

struct ModelInfo {
    let name: String
    let description: String
    let isSuggested: Bool

    static func modelsFor(provider: AIProvider) -> [ModelInfo] {
        switch provider {
        case .openai:
            return [
                ModelInfo(name: "gpt-4-turbo", description: "Sees your screen well, answers quickly.", isSuggested: true),
                ModelInfo(name: "gpt-4", description: "More capable but slower.", isSuggested: false),
                ModelInfo(name: "gpt-3.5-turbo", description: "Fastest and lowest cost.", isSuggested: false)
            ]
        case .anthropic:
            return [
                ModelInfo(name: "claude-3-5-sonnet-20241022", description: "Best balance of speed and capability.", isSuggested: true),
                ModelInfo(name: "claude-3-opus-20240229", description: "Most capable, higher cost.", isSuggested: false),
                ModelInfo(name: "claude-3-haiku-20240307", description: "Fastest and lowest cost.", isSuggested: false)
            ]
        default:
            return []
        }
    }
}

// MARK: - Provider Badge

struct ProviderBadge: View {
    let name: String
    let isDetected: Bool

    var body: some View {
        HStack {
            Text(name)
                .font(.system(size: 13, weight: .medium))

            if isDetected {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isDetected ? Color.green.opacity(0.2) : Color(nsColor: .controlBackgroundColor))
        .foregroundColor(isDetected ? .green : .primary)
        .cornerRadius(8)
    }
}

// MARK: - Model Row

struct ModelRow: View {
    let model: ModelInfo
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "circle.inset.filled" : "circle")
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? .blue : .secondary)

                VStack(alignment: .leading, spacing: 4) {
                    Text(model.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)

                    Text(model.description)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                if model.isSuggested {
                    Text("Suggested")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.2))
                        .foregroundColor(.blue)
                        .cornerRadius(4)
                }
            }
            .padding(16)
            .background(isSelected ? Color.blue.opacity(0.05) : Color(nsColor: .controlBackgroundColor))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Placeholder Views

struct VoiceSettingsView: View {
    var body: some View {
        Text("Voice Settings")
            .navigationTitle("Voice")
    }
}

struct ComputerControlSettingsView: View {
    var body: some View {
        Text("Computer Control Settings")
            .navigationTitle("Computer Control")
    }
}

struct ShortcutSettingsView: View {
    var body: some View {
        Text("Shortcut Settings")
            .navigationTitle("Shortcut")
    }
}

struct AboutView: View {
    var body: some View {
        Text("About Clicky")
            .navigationTitle("About")
    }
}
