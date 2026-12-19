//
//  SearchTools.swift
//  leanring-buddy
//
//  Web search tool definitions for information retrieval.
//  Enables Clicky to search the web for current, factual information.
//

import Foundation

struct SearchTools {

    // MARK: - Tool Definitions

    static let webSearchTool: [String: Any] = [
        "name": "web_search",
        "description": "Search the web for current, factual information. Use this when the user asks about something you don't know, wants recent/current data, or needs factual verification. Do NOT use for screen-related questions or actions.",
        "parameters": [
            "type": "object",
            "properties": [
                "query": [
                    "type": "string",
                    "description": "The search query. Be specific and concise. Examples: 'React 19 features', 'TypeScript vs JavaScript', 'latest Node.js version'"
                ]
            ],
            "required": ["query"]
        ]
    ]

    static let allSearchTools: [[String: Any]] = [
        webSearchTool
    ]

    // MARK: - Tool Handler

    @MainActor
    static func handleSearchToolCall(name: String, parameters: [String: Any]) async throws -> String {
        switch name {
        case "web_search":
            guard let query = parameters["query"] as? String else {
                throw SearchError.invalidParameters("Missing query parameter")
            }

            return try await performWebSearch(query: query)

        default:
            throw SearchError.unknownTool(name)
        }
    }

    // MARK: - Web Search Implementation

    private static func performWebSearch(query: String) async throws -> String {
        print("🔍 Web Search: \(query)")

        // Use DuckDuckGo Instant Answer API
        let searchURL = URL(string: "https://api.duckduckgo.com/")!
        var components = URLComponents(url: searchURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "no_html", value: "1"),
            URLQueryItem(name: "skip_disambig", value: "1")
        ]

        guard let requestURL = components.url else {
            throw SearchError.invalidResponse
        }

        var request = URLRequest(url: requestURL)
        request.setValue("Clicky/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 10

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw SearchError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            throw SearchError.searchFailed("HTTP \(httpResponse.statusCode)")
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SearchError.invalidResponse
        }

        // Extract relevant information
        var result = ""

        // Try to get the main answer/definition
        if let abstractText = json["AbstractText"] as? String, !abstractText.isEmpty {
            result += abstractText

            if let abstractSource = json["AbstractSource"] as? String, !abstractSource.isEmpty {
                result += " (Source: \(abstractSource))"
            }
        }

        // If no abstract, try definition
        if result.isEmpty, let definition = json["Definition"] as? String, !definition.isEmpty {
            result = definition

            if let definitionSource = json["DefinitionSource"] as? String, !definitionSource.isEmpty {
                result += " (Source: \(definitionSource))"
            }
        }

        // If still nothing, try answer
        if result.isEmpty, let answer = json["Answer"] as? String, !answer.isEmpty {
            result = answer
        }

        // Try related topics if main result is short
        if result.count < 100, let relatedTopics = json["RelatedTopics"] as? [[String: Any]], !relatedTopics.isEmpty {
            var additionalInfo: [String] = []

            for topic in relatedTopics.prefix(3) {
                if let text = topic["Text"] as? String, !text.isEmpty {
                    additionalInfo.append(text)
                }
            }

            if !additionalInfo.isEmpty {
                if !result.isEmpty {
                    result += "\n\nRelated: "
                }
                result += additionalInfo.joined(separator: " | ")
            }
        }

        // If we still have nothing useful
        if result.isEmpty || result.count < 20 {
            result = "I couldn't find specific information about '\(query)'. Try rephrasing your question or being more specific."
        }

        // Trim and clean up the result
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)

        // Limit length for TTS (max ~500 characters for natural speech)
        if result.count > 500 {
            result = String(result.prefix(500)) + "..."
        }

        print("✅ Search result (\(result.count) chars): \(result.prefix(100))...")
        return result
    }
}

// MARK: - Errors

enum SearchError: LocalizedError {
    case invalidParameters(String)
    case unknownTool(String)
    case invalidResponse
    case searchFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidParameters(let detail):
            return "Invalid search parameters: \(detail)"
        case .unknownTool(let name):
            return "Unknown search tool: \(name)"
        case .invalidResponse:
            return "Invalid response from search API"
        case .searchFailed(let detail):
            return "Search failed: \(detail)"
        }
    }
}
