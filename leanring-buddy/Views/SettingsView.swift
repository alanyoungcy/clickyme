//
//  SettingsView.swift
//  leanring-buddy
//
//  Settings UI for configuring LLM provider
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = SettingsViewModel()
    @ObservedObject private var notchManager = NotchManager.shared

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .imageScale(.large)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    displaySection
                    llmSection
                    testSection
                    examplesSection
                }
                .padding()
            }

            Divider()

            // Footer
            HStack {
                if viewModel.isTesting {
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("Testing connection...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else if let testResult = viewModel.testResult {
                    Label(
                        testResult.success ? "Connection successful!" : "Connection failed",
                        systemImage: testResult.success ? "checkmark.circle.fill" : "xmark.circle.fill"
                    )
                    .foregroundColor(testResult.success ? .green : .red)
                    .font(.caption)
                }

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    viewModel.save()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!viewModel.hasChanges)
            }
            .padding()
        }
        .frame(width: 600, height: 550)
    }

    // MARK: - Display Section

    private var displaySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Display")
                .font(.headline)

            if NotchDetector.hasNotch() {
                Toggle(isOn: $notchManager.isNotchModeEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notch Mode")
                            .font(.subheadline)
                        Text("Show Clicky in the MacBook notch area")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.switch)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "laptopcomputer")
                            .foregroundColor(.secondary)
                        Text("Notch Mode")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Text("Notch mode is only available on MacBook Pro models with a notch")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private var llmSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("OpenAI-Compatible LLM")
                .font(.headline)

            // Base URL
            VStack(alignment: .leading, spacing: 4) {
                Text("Base URL")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                TextField("https://api.openai.com/v1", text: $viewModel.baseURL)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .help("API endpoint (without /chat/completions)")

                Text("API endpoint (without /chat/completions)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Model
            VStack(alignment: .leading, spacing: 4) {
                Text("Model")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                HStack {
                    TextField("gpt-4o", text: $viewModel.model)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .help("Model identifier. Examples: auto, claude-opus-5-5, gpt-6.1-terra, gpt-6.2-sol")

                    Menu {
                        // AGIPlan auto models
                        Button("auto") { viewModel.model = "auto" }
                        Button("auto-max") { viewModel.model = "auto-max" }
                        Button("auto-fast") { viewModel.model = "auto-fast" }
                        Divider()
                        // Latest models
                        Button("claude-opus-5-5") { viewModel.model = "claude-opus-5-5" }
                        Button("claude-fable-5-2") { viewModel.model = "claude-fable-5-2" }
                        Button("gpt-6.1-terra") { viewModel.model = "gpt-6.1-terra" }
                        Button("gpt-6.2-sol") { viewModel.model = "gpt-6.2-sol" }
                        Button("gemini-4-carbon") { viewModel.model = "gemini-4-carbon" }
                        Divider()
                        // OpenAI models
                        Button("gpt-4o") { viewModel.model = "gpt-4o" }
                        Button("gpt-4o-mini") { viewModel.model = "gpt-4o-mini" }
                        Divider()
                        // Other models
                        Button("qwen4-max") { viewModel.model = "qwen4-max" }
                        Button("claude-3-5-sonnet-20241022") { viewModel.model = "claude-3-5-sonnet-20241022" }
                    } label: {
                        Image(systemName: "chevron.down.circle")
                            .foregroundColor(.secondary)
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 30)
                }

                Text("Model identifier for the API")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // API Key
            VStack(alignment: .leading, spacing: 4) {
                Text("API Key")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                HStack {
                    if viewModel.showAPIKey {
                        TextField("sk-...", text: $viewModel.apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    } else {
                        SecureField("sk-...", text: $viewModel.apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    }

                    Button {
                        viewModel.showAPIKey.toggle()
                    } label: {
                        Image(systemName: viewModel.showAPIKey ? "eye.slash" : "eye")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .frame(width: 30)
                }

                Text("Stored securely in Keychain")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var testSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                Task {
                    await viewModel.testConnection()
                }
            } label: {
                HStack {
                    Image(systemName: "network")
                    Text("Test Connection")
                }
            }
            .disabled(viewModel.isTesting || viewModel.apiKey.isEmpty)

            if let testResult = viewModel.testResult, !testResult.success {
                Text(testResult.message)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(8)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(4)
            }
        }
    }

    private var examplesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Example Configurations")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                exampleRow(
                    name: "OpenAI",
                    url: "https://api.openai.com/v1",
                    model: "gpt-4o"
                )

                exampleRow(
                    name: "APIYI (Qwen)",
                    url: "https://api.apiyi.com/v1",
                    model: "qwen4-max"
                )

                exampleRow(
                    name: "OpenRouter",
                    url: "https://openrouter.ai/api/v1",
                    model: "anthropic/claude-3.5-sonnet"
                )
            }
        }
    }

    private func exampleRow(name: String, url: String, model: String) -> some View {
        Button {
            viewModel.baseURL = url
            viewModel.model = model
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Text(model)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.right.circle")
                    .foregroundColor(.accentColor)
            }
            .padding(8)
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SettingsView()
}
