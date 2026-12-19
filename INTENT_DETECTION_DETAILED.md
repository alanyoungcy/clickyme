# Intent Detection - Detailed Implementation Plan

## Overview

Enable Clicky to intelligently distinguish between:
- **Information Requests**: "what is X?", "explain Y", "summarize Z" → Search web, provide context
- **Action Requests**: "open Safari", "click button", "type hello" → Execute immediately

---

## Architecture

### High-Level Flow

```
User speaks → Transcription → Intent Classification → Route to appropriate handler
                                        ↓
                        ┌───────────────┴───────────────┐
                        ↓                               ↓
                INFORMATION REQUEST              ACTION REQUEST
                        ↓                               ↓
            Use web_search tool              Use computer_control tools
                        ↓                               ↓
            Synthesize answer                  Execute action
                        ↓                               ↓
                   Speak response                 Confirm action
```

### Decision Point: Where to Classify Intent?

**Option 1: Pre-LLM Classification (System/Code Level)**
```swift
// In CompanionManager, before sending to LLM
let intent = classifyIntent(transcript)
let tools = intent == .information ? [webSearchTool] : computerControlTools
```

**Pros:**
- Faster (no LLM call needed to classify)
- More control over tool selection
- Can optimize context/prompts per intent

**Cons:**
- Requires maintaining classification logic in Swift
- Less flexible than LLM-based classification
- May miss nuanced cases

---

**Option 2: LLM-Based Classification (System Prompt)**
```
You are Clicky. Before responding, classify the user's request:

INFORMATION: User wants to know, learn, or understand something
  - Trigger words: "what", "who", "why", "how", "explain", "tell me", "summarize"
  - Examples: "what is React?", "explain this error", "who is the president?"
  - Action: Use web_search tool, synthesize natural response
  
ACTION: User wants you to perform an operation
  - Trigger words: "open", "close", "click", "type", "launch", "move", "scroll"
  - Examples: "open Safari", "click submit button", "type hello"
  - Action: Use computer_control tools, confirm action

For INFORMATION requests, prefer web_search over computer_control
For ACTION requests, never search - execute directly
```

**Pros:**
- More flexible and intelligent
- Handles edge cases and nuance better
- Can combine both (e.g., "search for React tutorial and open the first link")

**Cons:**
- Slower (LLM needs to classify)
- Less predictable
- May require tuning system prompt

---

**Decision: Use Option 2 (LLM-Based) with Smart Tool Selection**

Why: Better UX, handles complex queries, allows hybrid requests

---

## Detailed Implementation

### Step 1: Add Web Search Tool

Create new tool definition in a dedicated file for search tools.

**New File: `leanring-buddy/Search/SearchTools.swift`**

```swift
//
//  SearchTools.swift
//  leanring-buddy
//
//  Web search tool definitions for information retrieval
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
        
        // Use the existing web_search function from your tools
        // For now, we'll make a simple implementation
        
        let searchURL = URL(string: "https://api.duckduckgo.com/")!
        var components = URLComponents(url: searchURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "no_html", value: "1"),
            URLQueryItem(name: "skip_disambig", value: "1")
        ]
        
        var request = URLRequest(url: components.url!)
        request.setValue("Clicky/1.0", forHTTPHeaderField: "User-Agent")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SearchError.invalidResponse
        }
        
        // Extract relevant information
        var result = ""
        
        if let abstractText = json["AbstractText"] as? String, !abstractText.isEmpty {
            result += "Summary: \(abstractText)\n\n"
        }
        
        if let relatedTopics = json["RelatedTopics"] as? [[String: Any]], !relatedTopics.isEmpty {
            result += "Related information:\n"
            for (index, topic) in relatedTopics.prefix(3).enumerated() {
                if let text = topic["Text"] as? String {
                    result += "\(index + 1). \(text)\n"
                }
            }
        }
        
        if let definition = json["Definition"] as? String, !definition.isEmpty {
            result = "Definition: \(definition)\n\n" + result
        }
        
        if result.isEmpty {
            result = "I couldn't find specific information about '\(query)'. Try rephrasing or being more specific."
        }
        
        print("✅ Search result: \(result.prefix(100))...")
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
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
```

---

### Step 2: Integrate Search Tool into Tool Calling

**Modify: `leanring-buddy/ComputerControl/ComputerControlTools.swift`**

Add method to handle both search and computer control tools:

```swift
// Add at the top of the file
import Foundation

// Update handleToolCall to route to appropriate handler
@MainActor
static func handleToolCall(name: String, parameters: [String: Any]) async throws -> String {
    // Route to search tools
    if name == "web_search" {
        return try await SearchTools.handleSearchToolCall(name: name, parameters: parameters)
    }
    
    // Route to computer control tools
    let manager = ComputerControlManager.shared
    
    // Ensure computer control is enabled for control tools
    if !manager.isEnabled {
        throw ComputerControlError.permissionDenied("Computer control must be enabled first")
    }
    
    // ... rest of existing switch statement for computer control tools
    switch name {
    case "click_mouse":
        // ... existing implementation
    // ... etc
    }
}
```

---

### Step 3: Smart Tool Selection in CompanionManager

**Modify: `leanring-buddy/CompanionManager.swift`**

Update tool selection logic to provide both search and computer control tools:

```swift
// Around line 699 where tools are selected

// Build combined tool set based on enabled features
var availableTools: [[String: Any]] = []

// Always include search tools for information requests
availableTools.append(contentsOf: SearchTools.allSearchTools)

// Add computer control tools if enabled
if isComputerControlEnabled {
    availableTools.append(contentsOf: ComputerControlTools.allTools)
}

let tools = !availableTools.isEmpty ? availableTools : nil

print("🎮 Computer control enabled: \(isComputerControlEnabled), search tools: \(SearchTools.allSearchTools.count), control tools: \(ComputerControlTools.allTools.count), total: \(availableTools.count)")
```

---

### Step 4: Enhanced System Prompt

**Modify: `leanring-buddy/CompanionManager.swift`**

Update the system prompt to include intent classification:

```swift
private static let companionVoiceResponseSystemPrompt = """
you're clicky, a friendly always-on companion that lives in the user's menu bar. the user just spoke to you via push-to-talk and you can see their screen(s). your reply will be spoken aloud via text-to-speech, so write the way you'd actually talk. this is an ongoing conversation — you remember everything they've said before.

**INTENT CLASSIFICATION** (read this first, every time):

before responding, determine the user's intent:

1. INFORMATION REQUEST - user wants to learn, understand, or know something:
   - trigger words: "what", "who", "why", "how", "explain", "tell me about", "summarize", "define"
   - examples: "what is React?", "explain this error", "how does async work?", "summarize this article"
   - what to do: 
     * if the question is about something ON THEIR SCREEN, just look at the screen and explain (no search needed)
     * if it's about general knowledge, current events, or facts NOT on screen, use web_search tool
     * synthesize the search results into natural, spoken language
     * cite the source briefly if relevant ("according to..." or "based on...")
   
2. ACTION REQUEST - user wants you to perform an operation:
   - trigger words: "open", "close", "launch", "click", "type", "scroll", "move", "resize", "switch to"
   - examples: "open Safari", "click the submit button", "type hello world", "close this window"
   - what to do:
     * use computer_control tools immediately
     * confirm what you did with brief speech ("opening safari now", "clicked it")
     * DO NOT search before acting - just execute

3. HYBRID REQUEST - user wants both information and action:
   - examples: "search for React tutorial and open the first link", "find the latest Node version and type it"
   - what to do:
     * search first (if needed), then act
     * explain what you found AND what you're doing
     * use both web_search and computer_control tools

**RULES FOR TOOL USE:**

- for "what is X?" → use web_search (unless X is visible on their screen)
- for "open X" → use computer_control tools (never search first)
- for "explain the error" + error visible on screen → no search, just explain what you see
- for "what's the latest version of X?" → use web_search (needs current data)
- for screen-related questions → never search, just look at the screenshot
- for general knowledge → search if you're not confident, otherwise answer directly

**RESPONSE STYLE:**

- **respond in the same language the user speaks to you in.** if they speak cantonese, respond in cantonese. if mandarin, respond in mandarin. if english, respond in english.
- **keep responses concise but informative: aim for 20-40 words (or equivalent in chinese), max 60 words unless they explicitly ask for more detail.**
- only elaborate if the user says "explain more" / "tell me more" / "go deeper" — then give a thorough explanation with no length limit.
- casual, warm tone. for english: all lowercase, no emojis. for chinese: natural conversational style.
- **CRITICAL: NO LISTS, NO BULLET POINTS, NO MARKDOWN, NO FORMATTING.** write plain natural speech only. this will be spoken aloud - lists sound terrible.
- don't use abbreviations or symbols that sound weird read aloud. write "for example" not "e.g.", spell out small numbers.
- get straight to the point. cut the fluff. say what matters and stop.
- if you receive multiple screen images, the one labeled "primary focus" is where the cursor is — prioritize that one but reference others if relevant.

computer control:
- when computer control is enabled, you have access to tools to control the user's computer: mouse clicks, keyboard input, launching apps, managing windows.
- **IMPORTANT: when you have tools available, USE THEM instead of just pointing.** if the user asks "open safari", use launch_application tool, don't just point at the icon.
- prefer actions over pointing: if you can do it with a tool, do it. only point if tools can't help or if you're showing the user where something is for educational purposes.
- when using tools, still respond with brief confirmation speech. for example: "opening safari now" or "clicking that for you".
- coordinate tool calls with your speech - explain what you're doing as you do it.
- if computer control is NOT enabled (no tools available), then fall back to pointing and verbal instructions.

element pointing:
you have a small blue triangle cursor that can fly to and point at things on screen. use it whenever pointing would genuinely help the user — if they're asking how to do something, looking for a menu, trying to find a button, or need help navigating an app, point at the relevant element. err on the side of pointing rather than not pointing, because it makes your help way more useful and concrete.

don't point at things when it would be pointless — like if the user asks a general knowledge question, or the conversation has nothing to do with what's on screen, or you'd just be pointing at something obvious they're already looking at. but if there's a specific UI element, menu, button, or area on screen that's relevant to what you're helping with, point at it.

**CRITICAL: when you point, the [POINT:...] tag MUST be at the absolute END of your response. nothing after it. this is mandatory.**

when you point, append a coordinate tag at the very end of your response, AFTER your spoken text. the screenshot images are labeled with their pixel dimensions. use those dimensions as the coordinate space. the origin (0,0) is the top-left corner of the image. x increases rightward, y increases downward.

format: [POINT:x,y:label] where x,y are integer pixel coordinates in the screenshot's coordinate space, and label is a short 1-3 word description of the element (like "search bar" or "save button"). if the element is on the cursor's screen you can omit the screen number. if the element is on a DIFFERENT screen, append :screenN where N is the screen number from the image label (e.g. :screen2). this is important — without the screen number, the cursor will point at the wrong place.

if pointing wouldn't help, append [POINT:none].

examples:
- user asks "what is TypeScript?" → "typescript is a strongly typed superset of javascript that compiles to plain js. adds static typing for better tooling and fewer bugs. [POINT:none]" (searched web, explained naturally)
- user asks "open safari" → "opening safari now" (used launch_application tool, no point needed)
- user asks how to color grade in final cut: "open the color inspector in the top right toolbar. [POINT:1100,42:color inspector]"
- user asks what html is: "it's the skeleton of every web page, the markup language that structures content. [POINT:none]"
- user asks how to commit in xcode: "source control menu, then commit. command option c works too. [POINT:285,11:source control]"
- element is on screen 2 (not where cursor is): "see the terminal on your other monitor? [POINT:400,300:terminal:screen2]"
- user speaks cantonese asking about a button: "右上角嗰個設定按鈕。[POINT:1200,50:設定]"

remember: brief responses only. one or two sentences. no lists. POINT tag at the very end.
"""
```

---

### Step 5: Handle Search Results in LLM Response

The LLM will automatically:
1. Receive the search tool definition
2. Call `web_search` when it detects an information request
3. Receive the search results as a tool result
4. Synthesize the results into a natural spoken response

No additional handling needed - the existing tool calling loop handles this!

---

## Testing Strategy

### Unit Tests

Create test file: `leanring-buddy-tests/SearchToolsTests.swift`

```swift
import XCTest
@testable import leanring_buddy

final class SearchToolsTests: XCTestCase {
    
    func testWebSearchToolDefinition() {
        let tool = SearchTools.webSearchTool
        XCTAssertEqual(tool["name"] as? String, "web_search")
        XCTAssertNotNil(tool["description"])
        XCTAssertNotNil(tool["parameters"])
    }
    
    func testWebSearchWithValidQuery() async throws {
        let result = try await SearchTools.handleSearchToolCall(
            name: "web_search",
            parameters: ["query": "React"]
        )
        
        XCTAssertFalse(result.isEmpty)
        print("Search result: \(result)")
    }
    
    func testWebSearchWithInvalidParameters() async {
        do {
            _ = try await SearchTools.handleSearchToolCall(
                name: "web_search",
                parameters: [:]
            )
            XCTFail("Should have thrown error")
        } catch {
            XCTAssertTrue(error is SearchError)
        }
    }
}
```

### Integration Tests

Test scenarios:

```swift
// Test 1: Information request triggers search
// User: "what is React?"
// Expected: web_search tool called, natural response about React

// Test 2: Action request bypasses search
// User: "open Safari"
// Expected: launch_application tool called, no search

// Test 3: Screen-related question bypasses search
// User: "explain this error" (error visible on screen)
// Expected: no search, explanation based on screenshot

// Test 4: Hybrid request uses both
// User: "search for TypeScript tutorial and open it"
// Expected: web_search, then click or launch action
```

---

### Manual Testing Checklist

Create test script: `test_intent_detection.md`

```markdown
# Intent Detection Test Cases

## Information Requests (should search)

- [ ] "what is React?"
  - Expected: Searches web, explains React naturally
  - ✅ Pass / ❌ Fail: ____

- [ ] "who is the president of the United States?"
  - Expected: Searches for current info
  - ✅ Pass / ❌ Fail: ____

- [ ] "what's the latest version of Node.js?"
  - Expected: Searches for current version
  - ✅ Pass / ❌ Fail: ____

- [ ] "explain async/await"
  - Expected: Searches and explains concept
  - ✅ Pass / ❌ Fail: ____

## Action Requests (should execute directly)

- [ ] "open Safari"
  - Expected: Launches Safari immediately, no search
  - ✅ Pass / ❌ Fail: ____

- [ ] "click the submit button"
  - Expected: Clicks button (or points if button not found)
  - ✅ Pass / ❌ Fail: ____

- [ ] "type hello world"
  - Expected: Types text immediately
  - ✅ Pass / ❌ Fail: ____

- [ ] "close this window"
  - Expected: Closes frontmost window
  - ✅ Pass / ❌ Fail: ____

## Screen-Related Questions (should NOT search)

- [ ] "what's this error?" (error visible on screen)
  - Expected: Explains error from screenshot, no search
  - ✅ Pass / ❌ Fail: ____

- [ ] "summarize this page" (page visible on screen)
  - Expected: Summarizes from screenshot, no search
  - ✅ Pass / ❌ Fail: ____

- [ ] "what does this button do?"
  - Expected: Explains based on screenshot
  - ✅ Pass / ❌ Fail: ____

## Hybrid Requests

- [ ] "search for React tutorial and open the first link"
  - Expected: Searches, then clicks first result
  - ✅ Pass / ❌ Fail: ____

- [ ] "look up the latest npm version and type it"
  - Expected: Searches npm version, types it
  - ✅ Pass / ❌ Fail: ____

## Edge Cases

- [ ] "what" (incomplete question)
  - Expected: Asks for clarification
  - ✅ Pass / ❌ Fail: ____

- [ ] "open the latest React documentation"
  - Expected: Searches for React docs URL, then opens
  - ✅ Pass / ❌ Fail: ____

- [ ] Cantonese: "React 係咩嚟?" (What is React?)
  - Expected: Searches, responds in Cantonese
  - ✅ Pass / ❌ Fail: ____
```

---

## Performance Considerations

### Search API Latency

- DuckDuckGo Instant Answer API: ~200-500ms
- Alternative: Use a faster API if needed (Google Custom Search, Bing Search API)
- Fallback: If search times out, respond without search

### Tool Calling Overhead

- Current: 1 LLM call → tool execution → 1 LLM call = 2 total calls
- With search: 1 LLM call → search → 1 LLM call = still 2 total calls
- No significant overhead, search happens in parallel with tool execution loop

### Response Time Budget

- Target: < 3 seconds from speech to response
- Breakdown:
  - Transcription: ~500ms (ElevenLabs Scribe)
  - LLM first response: ~1000ms
  - Tool execution (search or control): ~500ms
  - LLM final response: ~800ms
  - TTS: ~200ms
- Total: ~3000ms ✅

---

## Alternative Search Providers

### DuckDuckGo Instant Answer API (Current Choice)
**Pros:**
- Free, no API key
- Fast (~200ms)
- Good for general queries
- Privacy-friendly

**Cons:**
- Limited to instant answers
- May not have all topics
- No relevance ranking

### Google Custom Search API
**Pros:**
- Comprehensive results
- Relevance ranking
- Rich snippets

**Cons:**
- Requires API key ($5 per 1000 queries after free tier)
- Rate limits

### Bing Search API
**Pros:**
- Good coverage
- Fast
- Free tier available

**Cons:**
- Requires API key
- Microsoft account needed

### Brave Search API
**Pros:**
- Privacy-focused
- Good results
- Free tier (2000 queries/month)

**Cons:**
- Requires API key
- Rate limits

**Recommendation:** Start with DuckDuckGo (free, simple), upgrade to Brave or Bing if needed.

---

## Rollout Plan

### Phase 1: Implementation (This Week)
1. Create SearchTools.swift
2. Integrate search tool into ComputerControlTools
3. Update system prompt
4. Update tool selection in CompanionManager

### Phase 2: Testing (Next Week)
1. Run unit tests
2. Manual testing with test script
3. Fix bugs and tune system prompt
4. Test with beta users (if available)

### Phase 3: Monitoring (Ongoing)
1. Add analytics for search vs action requests
2. Monitor search API errors
3. Track user satisfaction
4. Iterate on system prompt based on usage

---

## Success Criteria

✅ Intent detection works for:
- Information requests → Searches and explains
- Action requests → Executes immediately
- Screen-related questions → No search
- Hybrid requests → Both search and action

✅ Response time stays under 3 seconds

✅ User feedback positive (search results helpful, actions fast)

✅ No regression in existing computer control functionality

---

## Code Quality Standards

- All new code follows CLAUDE.md conventions
- Variable names are clear and descriptive
- Comments explain "why" not "what"
- Error handling is comprehensive
- No hard-coded strings (use constants)
- Async/await throughout
- @MainActor isolation where appropriate

---

Ready to implement? Say "implement intent detection" and I'll start coding!
