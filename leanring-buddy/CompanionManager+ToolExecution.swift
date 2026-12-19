//
//  CompanionManager+ToolExecution.swift
//  leanring-buddy
//
//  Proper OpenAI-style tool execution loop
//

import Foundation
import CoreGraphics

extension CompanionManager {

    /// Execute tools in a loop until we get a final text response
    func executeToolLoop(
        initialResponse: String,
        messages: inout [LLMMessage],
        tools: [[String: Any]]?,
        llmClient: any LLMClient,
        imageData: [ImageData]?
    ) async throws -> String {

        var currentResponse = initialResponse
        var iterations = 0
        let maxIterations = 5 // Prevent infinite loops

        while iterations < maxIterations {
            iterations += 1

            // Check if response contains tool calls
            let toolCalls = parseToolCalls(from: currentResponse)

            if toolCalls.isEmpty {
                // No more tool calls, this is the final response
                print("✅ Tool loop complete after \(iterations) iteration(s)")
                return currentResponse
            }

            print("🔧 Found \(toolCalls.count) tool call(s) in iteration \(iterations)")

            // Execute each tool
            var toolResults: [LLMMessage] = []
            for toolCall in toolCalls {
                let result = try await executeSingleTool(toolCall)

                // Add tool result to messages
                toolResults.append(LLMMessage(
                    role: "tool",
                    content: result,
                    name: toolCall.name,
                    toolCallId: toolCall.id
                ))
            }

            // Add tool results to conversation
            messages.append(contentsOf: toolResults)

            // Get next response from LLM
            print("🔄 Getting next LLM response with tool results...")
            currentResponse = ""
            let stream = try await llmClient.sendMessage(
                messages: messages,
                includeImages: nil, // Don't send images again in tool loop
                stream: true,
                tools: tools
            )

            for try await chunk in stream {
                currentResponse += chunk
            }

            print("🧠 Next response: \(currentResponse.prefix(100))...")
        }

        print("⚠️ Tool loop reached max iterations (\(maxIterations))")
        return currentResponse
    }

    /// Parse tool calls from LLM response
    func parseToolCalls(from response: String) -> [ToolCall] {
        var toolCalls: [ToolCall] = []

        // Try to parse as JSON first (non-streaming format)
        if let data = response.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let calls = json["tool_calls"] as? [[String: Any]] {

            for call in calls {
                if let id = call["id"] as? String,
                   let function = call["function"] as? [String: Any],
                   let name = function["name"] as? String,
                   let argsString = function["arguments"] as? String,
                   let argsData = argsString.data(using: .utf8),
                   let args = try? JSONSerialization.jsonObject(with: argsData) as? [String: Any] {

                    toolCalls.append(ToolCall(id: id, name: name, arguments: args))
                }
            }
        }

        // If no tool calls found, response is final text
        return toolCalls
    }

    /// Execute a single tool and return the result
    func executeSingleTool(_ toolCall: ToolCall) async throws -> String {
        print("🔧 Executing tool: \(toolCall.name)")

        switch toolCall.name {

        // Application tools
        case "launch_application":
            guard let appName = toolCall.arguments["application"] as? String else {
                return "Error: Missing application name"
            }
            _ = try await ApplicationHelper.shared.launchApplication(name: appName)
            print("🚀 ApplicationHelper: Launched \(appName)")
            return "Launched \(appName)"

        case "switch_application":
            guard let appName = toolCall.arguments["application"] as? String else {
                return "Error: Missing application name"
            }
            try await ApplicationHelper.shared.switchToApplication(name: appName)
            print("🔄 ApplicationHelper: Switched to \(appName)")
            return "Switched to \(appName)"

        // Mouse tools
        case "click_mouse":
            guard let x = toolCall.arguments["x"] as? Double,
                  let y = toolCall.arguments["y"] as? Double else {
                return "Error: Missing x or y coordinate"
            }
            let point = CGPoint(x: x, y: y)
            try await MouseHelper.shared.click(at: point, button: .left)
            print("🖱️ MouseHelper: Clicked at (\(x), \(y))")
            return "Clicked at (\(Int(x)), \(Int(y)))"

        case "double_click_mouse":
            guard let x = toolCall.arguments["x"] as? Double,
                  let y = toolCall.arguments["y"] as? Double else {
                return "Error: Missing x or y coordinate"
            }
            let point = CGPoint(x: x, y: y)
            try await MouseHelper.shared.doubleClick(at: point)
            print("🖱️ MouseHelper: Double-clicked at (\(x), \(y))")
            return "Double-clicked at (\(Int(x)), \(Int(y)))"

        // Keyboard tools
        case "type_text":
            guard let text = toolCall.arguments["text"] as? String else {
                return "Error: Missing text"
            }
            try await KeyboardHelper.shared.type(text)
            print("⌨️ KeyboardHelper: Typed \(text.count) characters")
            return "Typed: \(text)"

        case "press_key":
            // Simplified - just return success for now
            // TODO: Implement proper key code mapping
            return "Key press acknowledged"

        // Window tools
        case "list_windows":
            let windows = try await WindowHelper.shared.listWindows()
            let summary = "Found \(windows.count) windows"
            print("🪟 WindowHelper: Listed \(windows.count) windows")
            return summary

        default:
            print("⚠️ Unknown tool: \(toolCall.name)")
            return "Tool '\(toolCall.name)' not implemented"
        }
    }
}

// MARK: - Supporting Types

struct ToolCall {
    let id: String
    let name: String
    let arguments: [String: Any]
}
