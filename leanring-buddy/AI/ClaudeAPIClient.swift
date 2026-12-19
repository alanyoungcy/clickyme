//
//  ClaudeAPIClient.swift
//  leanring-buddy
//
//  LLMClient protocol wrapper for Claude API with tool calling support
//

import Foundation
import CoreGraphics

class ClaudeAPIClient: LLMClient {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let language: AppLanguage
    private let session: URLSession

    init(baseURL: String, model: String, apiKey: String, language: AppLanguage) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.language = language

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 120
        config.timeoutIntervalForResource = 300
        config.waitsForConnectivity = true
        config.urlCache = nil
        config.httpCookieStorage = nil
        self.session = URLSession(configuration: config)
    }

    func sendMessage(
        messages: [LLMMessage],
        includeImages: [ImageData]?,
        stream: Bool,
        tools: [[String: Any]]? = nil
    ) async throws -> AsyncThrowingStream<String, Error> {

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    // Build system prompt
                    let systemPrompt = SystemPromptBuilder.build(for: language)

                    // Convert to Claude message format
                    var claudeMessages = try self.buildClaudeMessages(messages, images: includeImages)

                    // Tool calling loop - keep calling until we get a final text response
                    var toolCallCount = 0
                    let maxToolCalls = 10 // Prevent infinite loops

                    while toolCallCount < maxToolCalls {
                        // Send request to Claude
                        let response = try await self.sendClaudeRequest(
                            systemPrompt: systemPrompt,
                            messages: claudeMessages,
                            tools: tools
                        )

                        // Check if response contains tool calls
                        if let toolUses = self.extractToolUses(from: response) {
                            print("🔧 Claude requested \(toolUses.count) tool call(s)")
                            toolCallCount += 1

                            // Add assistant's tool_use message to history
                            if let content = response["content"] {
                                claudeMessages.append([
                                    "role": "assistant",
                                    "content": content
                                ])
                            }

                            // Execute tools and build tool_result message
                            var toolResults: [[String: Any]] = []
                            for toolUse in toolUses {
                                guard let toolId = toolUse["id"] as? String,
                                      let toolName = toolUse["name"] as? String,
                                      let toolInput = toolUse["input"] as? [String: Any] else {
                                    continue
                                }

                                print("🔧 Executing tool: \(toolName) with id: \(toolId)")

                                // Execute the tool (automatically hops to MainActor)
                                let result: String
                                do {
                                    result = try await ComputerControlTools.handleToolCall(
                                        name: toolName,
                                        parameters: toolInput
                                    )
                                } catch {
                                    result = "Error: \(error.localizedDescription)"
                                }

                                toolResults.append([
                                    "type": "tool_result",
                                    "tool_use_id": toolId,
                                    "content": result
                                ])
                            }

                            // Add tool results as new user message
                            claudeMessages.append([
                                "role": "user",
                                "content": toolResults
                            ])

                            // Loop again to get Claude's response after tool execution
                            continue
                        }

                        // No tool calls - extract text and return
                        if let content = response["content"] as? [[String: Any]] {
                            var finalText = ""
                            for block in content {
                                if let type = block["type"] as? String,
                                   type == "text",
                                   let text = block["text"] as? String {
                                    finalText += text
                                }
                            }

                            continuation.yield(finalText)
                            continuation.finish()
                            return
                        }

                        // No content found
                        throw LLMError.invalidResponse
                    }

                    // Hit max tool calls
                    throw LLMError.apiError(statusCode: -1, message: "Max tool call iterations reached")

                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    // MARK: - Private Helpers

    private func buildClaudeMessages(_ messages: [LLMMessage], images: [ImageData]?) throws -> [[String: Any]] {
        var claudeMessages: [[String: Any]] = []

        for (index, message) in messages.enumerated() {
            var contentBlocks: [[String: Any]] = []

            // Add images to the last user message
            if message.role == "user" && index == messages.count - 1 && images != nil && !images!.isEmpty {
                for (imageIndex, image) in images!.enumerated() {
                    contentBlocks.append([
                        "type": "image",
                        "source": [
                            "type": "base64",
                            "media_type": image.mimeType,
                            "data": image.base64String
                        ]
                    ])
                    contentBlocks.append([
                        "type": "text",
                        "text": "Screen \(imageIndex + 1)"
                    ])
                }
            }

            // Add text content
            contentBlocks.append([
                "type": "text",
                "text": message.content
            ])

            claudeMessages.append([
                "role": message.role,
                "content": contentBlocks
            ])
        }

        return claudeMessages
    }

    private func sendClaudeRequest(
        systemPrompt: String,
        messages: [[String: Any]],
        tools: [[String: Any]]?
    ) async throws -> [String: Any] {
        let url = URL(string: baseURL)!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "system": systemPrompt,
            "messages": messages
        ]

        if let tools = tools, !tools.isEmpty {
            body["tools"] = tools
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw LLMError.apiError(statusCode: httpResponse.statusCode, message: errorMessage)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LLMError.invalidResponse
        }

        return json
    }

    private func extractToolUses(from response: [String: Any]) -> [[String: Any]]? {
        guard let content = response["content"] as? [[String: Any]] else {
            return nil
        }

        let toolUses = content.filter { block in
            (block["type"] as? String) == "tool_use"
        }

        return toolUses.isEmpty ? nil : toolUses
    }
}
