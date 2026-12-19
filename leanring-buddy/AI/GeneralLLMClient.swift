//
//  GeneralLLMClient.swift
//  leanring-buddy
//
//  Generic LLM client (OpenAI-compatible Chat Completions API)
//

import Foundation

class GeneralLLMClient: LLMClient {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let language: AppLanguage

    init(baseURL: String, model: String, apiKey: String, language: AppLanguage) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.language = language
    }

    func sendMessage(
        messages: [LLMMessage],
        includeImages: [ImageData]?,
        stream: Bool,
        tools: [[String: Any]]? = nil
    ) async throws -> AsyncThrowingStream<String, Error> {

        // Build messages with system prompt
        var fullMessages = [LLMMessage]()
        fullMessages.append(LLMMessage(role: "system", content: SystemPromptBuilder.build(for: language)))
        fullMessages.append(contentsOf: messages)

        // Build request body with tools support
        var requestBody: [String: Any] = [
            "model": model,
            "messages": buildMessagesArray(fullMessages, images: includeImages),
            "max_tokens": 4000,
            "stream": stream
        ]

        // Add tools if provided (OpenAI format)
        if let tools = tools, !tools.isEmpty {
            requestBody["tools"] = convertToOpenAIToolFormat(tools)
        }

        // Debug: Log request details
        print("🔍 LLM Request: model=\(model), messages=\((fullMessages.count)), images=\(includeImages?.count ?? 0), stream=\(stream), tools=\(tools?.count ?? 0)")

        // Make HTTP request
        let url = URL(string: "\(baseURL)/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        // If tools are provided, we need to handle tool calling loop (non-streaming for now)
        if tools != nil && !tools!.isEmpty {
            return try await handleToolCallingLoop(request: request, initialMessages: fullMessages, images: includeImages, tools: tools!)
        }

        if stream {
            return try await streamResponse(request: request)
        } else {
            return try await nonStreamResponse(request: request)
        }
    }

    // MARK: - Tool Calling Support

    private func handleToolCallingLoop(
        request: URLRequest,
        initialMessages: [LLMMessage],
        images: [ImageData]?,
        tools: [[String: Any]]
    ) async throws -> AsyncThrowingStream<String, Error> {
        return AsyncThrowingStream { continuation in
            Task {
                do {
                    var messages = initialMessages
                    var iterationCount = 0
                    let maxIterations = 10

                    while iterationCount < maxIterations {
                        iterationCount += 1

                        // Build request with current messages
                        var requestBody: [String: Any] = [
                            "model": model,
                            "messages": buildMessagesArray(messages, images: iterationCount == 1 ? images : nil),
                            "max_tokens": 4000,
                            "tools": convertToOpenAIToolFormat(tools)
                        ]

                        var currentRequest = request
                        currentRequest.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

                        // Send request
                        let (data, response) = try await URLSession.shared.data(for: currentRequest)

                        guard let httpResponse = response as? HTTPURLResponse else {
                            throw LLMError.invalidResponse
                        }

                        guard httpResponse.statusCode == 200 else {
                            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
                            print("❌ LLM API error (\(httpResponse.statusCode)): \(errorMessage)")
                            throw LLMError.httpError(statusCode: httpResponse.statusCode)
                        }

                        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              let choices = json["choices"] as? [[String: Any]],
                              let firstChoice = choices.first,
                              let message = firstChoice["message"] as? [String: Any] else {
                            throw LLMError.invalidResponse
                        }

                        // Check if there are tool calls
                        if let toolCalls = message["tool_calls"] as? [[String: Any]], !toolCalls.isEmpty {
                            print("🔧 LLM requested \(toolCalls.count) tool call(s)")

                            // Add assistant message to history (we'll use a simplified format)
                            let assistantContent = message["content"] as? String ?? ""
                            if !assistantContent.isEmpty {
                                messages.append(LLMMessage(role: "assistant", content: assistantContent))
                            }

                            // Execute each tool and collect results as a user message
                            var toolResultsText = "Tool execution results:\n\n"

                            for toolCall in toolCalls {
                                guard let function = toolCall["function"] as? [String: Any],
                                      let toolName = function["name"] as? String,
                                      let argumentsString = function["arguments"] as? String,
                                      let argumentsData = argumentsString.data(using: .utf8),
                                      let arguments = try? JSONSerialization.jsonObject(with: argumentsData) as? [String: Any] else {
                                    continue
                                }

                                print("🔧 Executing tool: \(toolName)")

                                // Execute tool on main actor
                                let result: String
                                do {
                                    result = try await ComputerControlTools.handleToolCall(
                                        name: toolName,
                                        parameters: arguments
                                    )
                                    print("✅ Tool result: \(result)")
                                } catch {
                                    result = "Error: \(error.localizedDescription)"
                                    print("❌ Tool error: \(result)")
                                }

                                toolResultsText += "Tool: \(toolName)\nResult: \(result)\n\n"
                            }

                            // Add tool results as user message (simplified approach)
                            messages.append(LLMMessage(role: "user", content: toolResultsText))

                            // Loop again to get final response
                            continue
                        }

                        // No tool calls - return the text response
                        if let content = message["content"] as? String {
                            continuation.yield(content)
                            continuation.finish()
                            return
                        }

                        throw LLMError.invalidResponse
                    }

                    throw LLMError.apiError(statusCode: -1, message: "Max tool call iterations reached")
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func convertToOpenAIToolFormat(_ tools: [[String: Any]]) -> [[String: Any]] {
        // Convert from Claude tool format to OpenAI tool format
        return tools.map { tool in
            [
                "type": "function",
                "function": [
                    "name": tool["name"] ?? "",
                    "description": tool["description"] ?? "",
                    "parameters": tool["parameters"] ?? [:]
                ]
            ]
        }
    }

    // MARK: - Private Helpers

    private func buildMessagesArray(_ messages: [LLMMessage], images: [ImageData]?) -> [[String: Any]] {
        var result: [[String: Any]] = []

        for message in messages {
            if message.role == "user" && images != nil && !images!.isEmpty {
                // Last user message with images
                var contentArray: [[String: Any]] = []

                // Add images first
                for image in images! {
                    contentArray.append([
                        "type": "image_url",
                        "image_url": ["url": image.dataURI]
                    ])
                }

                // Then add text
                contentArray.append([
                    "type": "text",
                    "text": message.content
                ])

                result.append([
                    "role": message.role,
                    "content": contentArray
                ])
            } else {
                // Regular text message
                result.append([
                    "role": message.role,
                    "content": message.content
                ])
            }
        }

        return result
    }

    private func streamResponse(request: URLRequest) async throws -> AsyncThrowingStream<String, Error> {
        let (bytes, response) = try await URLSession.shared.bytes(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            // Read error response body for debugging
            var errorData = Data()
            for try await byte in bytes {
                errorData.append(byte)
            }
            if let errorBody = String(data: errorData, encoding: .utf8) {
                print("❌ LLM API error (\(httpResponse.statusCode)): \(errorBody)")
            }
            throw LLMError.httpError(statusCode: httpResponse.statusCode)
        }

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    var buffer = Data() // Use Data instead of String to preserve UTF-8 encoding

                    for try await byte in bytes {
                        buffer.append(byte)

                        // SSE format: "data: {...}\n\n"
                        // Check if we have a complete message (ends with \n\n)
                        if buffer.count >= 2 && buffer.suffix(2) == Data([0x0A, 0x0A]) {
                            // Convert accumulated bytes to String with proper UTF-8 decoding
                            guard let bufferString = String(data: buffer, encoding: .utf8) else {
                                buffer.removeAll()
                                continue
                            }

                            let lines = bufferString.split(separator: "\n")

                            for line in lines {
                                if line.hasPrefix("data: ") {
                                    let dataStr = String(line.dropFirst(6))

                                    if dataStr == "[DONE]" {
                                        continuation.finish()
                                        return
                                    }

                                    if let data = dataStr.data(using: .utf8),
                                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                                       let choices = json["choices"] as? [[String: Any]],
                                       let firstChoice = choices.first,
                                       let delta = firstChoice["delta"] as? [String: Any],
                                       let content = delta["content"] as? String {
                                        continuation.yield(content)
                                    }
                                }
                            }

                            buffer.removeAll()
                        }
                    }

                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func nonStreamResponse(request: URLRequest) async throws -> AsyncThrowingStream<String, Error> {
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw LLMError.apiError(statusCode: httpResponse.statusCode, message: errorMessage)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw LLMError.invalidResponse
        }

        // Return as single-item stream
        return AsyncThrowingStream { continuation in
            continuation.yield(content)
            continuation.finish()
        }
    }
}

// MARK: - OpenAI-Compatible LLM Client (Generic)

class OpenAICompatibleLLMClient: LLMClient {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let language: AppLanguage

    init(baseURL: String, model: String, apiKey: String, language: AppLanguage) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.language = language
    }

    func sendMessage(
        messages: [LLMMessage],
        includeImages: [ImageData]?,
        stream: Bool,
        tools: [[String: Any]]? = nil
    ) async throws -> AsyncThrowingStream<String, Error> {

        // Delegate to GeneralLLMClient implementation (same OpenAI format)
        let client = GeneralLLMClient(baseURL: baseURL, model: model, apiKey: apiKey, language: language)
        return try await client.sendMessage(messages: messages, includeImages: includeImages, stream: stream, tools: tools)
    }
}

// MARK: - Errors

enum LLMError: LocalizedError {
    case invalidResponse
    case httpError(statusCode: Int)
    case apiError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from LLM API"
        case .httpError(let code):
            return "HTTP error: \(code)"
        case .apiError(let code, let message):
            return "LLM API error (\(code)): \(message)"
        }
    }
}
