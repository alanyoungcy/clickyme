//
//  SettingsViewModel.swift
//  leanring-buddy
//
//  ViewModel for Settings UI
//

import Foundation
import SwiftUI
import Combine

@MainActor
class SettingsViewModel: ObservableObject {
    @Published var baseURL: String = ""
    @Published var model: String = ""
    @Published var apiKey: String = ""
    @Published var showAPIKey: Bool = false

    @Published var isTesting: Bool = false
    @Published var testResult: TestResult?

    private let originalBaseURL: String
    private let originalModel: String
    private let originalAPIKey: String

    struct TestResult {
        let success: Bool
        let message: String
    }

    var hasChanges: Bool {
        return baseURL != originalBaseURL
            || model != originalModel
            || apiKey != originalAPIKey
    }

    init() {
        let config = SettingsManager.shared.getLLMConfig()
        self.baseURL = config.baseURL
        self.model = config.model
        self.apiKey = config.apiKey ?? ""

        self.originalBaseURL = config.baseURL
        self.originalModel = config.model
        self.originalAPIKey = config.apiKey ?? ""
    }

    func save() {
        SettingsManager.shared.updateLLMConfig(
            baseURL: baseURL,
            model: model,
            apiKey: apiKey
        )

        print("✅ Settings saved and clients reloaded")
    }

    func testConnection() async {
        guard !apiKey.isEmpty else {
            testResult = TestResult(
                success: false,
                message: "API key is required"
            )
            return
        }

        isTesting = true
        testResult = nil

        do {
            // Create a test LLM client with current settings
            let testClient = GeneralLLMClient(
                baseURL: baseURL,
                model: model,
                apiKey: apiKey,
                language: .english
            )

            // Send a simple test message
            let messages = [
                LLMMessage(role: "user", content: "Hello, this is a test. Reply with just 'OK'.")
            ]

            let stream = try await testClient.sendMessage(
                messages: messages,
                includeImages: nil,
                stream: false
            )

            var response = ""
            for try await chunk in stream {
                response += chunk
            }

            if response.isEmpty {
                testResult = TestResult(
                    success: false,
                    message: "Empty response from API"
                )
            } else {
                testResult = TestResult(
                    success: true,
                    message: "Connection successful! Response: \(response.prefix(50))"
                )
            }

        } catch {
            testResult = TestResult(
                success: false,
                message: "Error: \(error.localizedDescription)"
            )
        }

        isTesting = false
    }
}
