//
//  ClaudeAPIClient.swift
//  leanring-buddy
//
//  LLMClient protocol wrapper for existing ClaudeAPI (legacy Cloudflare Worker proxy)
//

import Foundation

class ClaudeAPIClient: LLMClient {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let language: AppLanguage
    private var claudeAPI: ClaudeAPI

    init(baseURL: String, model: String, apiKey: String, language: AppLanguage) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.language = language
        self.claudeAPI = ClaudeAPI(proxyURL: baseURL, model: model)
    }

    func sendMessage(
        messages: [LLMMessage],
        includeImages: [ImageData]?,
        stream: Bool
    ) async throws -> AsyncThrowingStream<String, Error> {

        // Build system prompt with language instruction
        let systemPrompt = SystemPromptBuilder.build(for: language)

        // Convert messages to Claude format
        var conversationHistory: [(String, String)] = []
        for i in stride(from: 0, to: messages.count - 1, by: 2) {
            if i + 1 < messages.count,
               messages[i].role == "user",
               messages[i + 1].role == "assistant" {
                conversationHistory.append((messages[i].content, messages[i + 1].content))
            }
        }

        // Last message should be user message
        let userPrompt = messages.last?.content ?? ""

        // Convert images to Claude format
        let claudeImages = includeImages?.map { imageData in
            (data: imageData.data, label: "Screen \(includeImages?.firstIndex(where: { $0.data == imageData.data }) ?? 0)")
        } ?? []

        if stream {
            return AsyncThrowingStream { continuation in
                Task {
                    do {
                        var lastEmittedText = ""

                        let (finalText, _) = try await claudeAPI.analyzeImageStreaming(
                            images: claudeImages,
                            systemPrompt: systemPrompt,
                            conversationHistory: conversationHistory,
                            userPrompt: userPrompt
                        ) { accumulatedText in
                            // Only emit the new delta
                            if accumulatedText != lastEmittedText {
                                let delta = String(accumulatedText.dropFirst(lastEmittedText.count))
                                continuation.yield(delta)
                                lastEmittedText = accumulatedText
                            }
                        }

                        // Emit any remaining text
                        if finalText != lastEmittedText {
                            let delta = String(finalText.dropFirst(lastEmittedText.count))
                            continuation.yield(delta)
                        }

                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }
            }
        } else {
            // Non-streaming
            return AsyncThrowingStream { continuation in
                Task {
                    do {
                        let (text, _) = try await claudeAPI.analyzeImage(
                            images: claudeImages,
                            systemPrompt: systemPrompt,
                            conversationHistory: conversationHistory,
                            userPrompt: userPrompt
                        )

                        continuation.yield(text)
                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }
            }
        }
    }
}
