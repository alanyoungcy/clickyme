# Tool Execution Issue - Critical Fix Needed

## 🚨 Problem Identified

The app has **tool definitions** but **NO tool execution loop**. This causes:

1. ❌ **Tool calling loop** - LLM suggests tools but they never execute
2. ❌ **Screenshot spam** - Screenshot tool kept being called without results
3. ❌ **Tasks don't complete** - "Open Safari and check weather" fails because tools aren't executed

## 🔍 Root Cause

Looking at `CompanionManager.swift` lines 760-840:

```swift
// Tools are passed to LLM ✅
let stream = try await llmClient.sendMessage(
    messages: llmMessages,
    tools: tools  // ✅ Tools provided
)

// Response is received ✅
for try await chunk in stream {
    fullResponseText += chunk
}

// BUT NO TOOL EXECUTION! ❌
// Missing:
// 1. Parse tool_calls from response
// 2. Execute each tool
// 3. Send results back to LLM
// 4. Loop until final response
```

The proper OpenAI tool calling flow is:
```
1. Send message + tools → API
2. Get response with tool_calls array
3. Execute each tool locally
4. Send tool results back → API
5. Get final text response
6. Display/speak response
```

**Current code only does steps 1-2, then skips to 6!**

## ⚡ Quick Fix Applied (Temporary)

**What I did:**
1. ✅ **Commented out screenshot tool** - Stops screenshot spam
2. ✅ **Improved system prompt** - Better task guidance
3. ✅ **Reduced tool count** - 18 tools instead of 19

**What still doesn't work:**
- ❌ Tools still aren't executed
- ❌ Multi-step tasks ("open Safari and search") won't work
- ❌ The LLM will just respond with text instead of using tools

## 🔧 Proper Fix Required (Complex - 2-3 hours)

Need to add tool execution loop in `CompanionManager.swift` after line 781:

```swift
var toolIterations = 0
let maxToolIterations = 5

while toolIterations < maxToolIterations {
    // 1. Check if response contains tool calls
    let toolCalls = parseToolCallsFromResponse(fullResponseText)
    
    if toolCalls.isEmpty {
        // No more tools, we have final response
        break
    }
    
    // 2. Execute each tool
    var toolResults: [[String: Any]] = []
    for toolCall in toolCalls {
        let result = try await executeToolCall(toolCall)
        toolResults.append([
            "tool_call_id": toolCall.id,
            "role": "tool",
            "content": result
        ])
    }
    
    // 3. Add tool results to conversation
    llmMessages.append(contentsOf: toolResults)
    
    // 4. Get next LLM response
    let nextStream = try await llmClient.sendMessage(
        messages: llmMessages,
        includeImages: nil,  // Don't send screenshots again
        stream: true,
        tools: tools
    )
    
    fullResponseText = ""
    for try await chunk in nextStream {
        fullResponseText += chunk
    }
    
    toolIterations += 1
}

// Now fullResponseText has the final response
// Continue with TTS...
```

## 📝 Functions Needed

### 1. Parse Tool Calls
```swift
struct ToolCall {
    let id: String
    let name: String
    let arguments: [String: Any]
}

func parseToolCallsFromResponse(_ response: String) -> [ToolCall] {
    // Parse JSON tool_calls from LLM response
    // OpenAI format: { "tool_calls": [{ "id": "...", "function": { "name": "...", "arguments": "{...}" }}]}
}
```

### 2. Execute Tool
```swift
func executeToolCall(_ toolCall: ToolCall) async throws -> String {
    switch toolCall.name {
    case "launch_application":
        let app = toolCall.arguments["application"] as? String
        try await ApplicationHelper.shared.launch(applicationName: app!)
        return "Launched \(app!)"
        
    case "click_mouse":
        let x = toolCall.arguments["x"] as? Double
        let y = toolCall.arguments["y"] as? Double
        try await MouseHelper.shared.click(at: CGPoint(x: x!, y: y!))
        return "Clicked at (\(x!), \(y!))"
        
    // ... all other tools
        
    default:
        return "Tool \(toolCall.name) not found"
    }
}
```

## 🎯 Why This Matters

**Without tool execution:**
- ❌ "Open Safari" - Just says it will, doesn't do it
- ❌ "Click the button" - Describes button, doesn't click
- ❌ "Check weather" - Can't actually search

**With tool execution:**
- ✅ "Open Safari" - Actually launches Safari
- ✅ "Click the button" - Physically clicks it
- ✅ "Check weather" - Opens Safari, searches, reads results

## 🚀 Recommendation

**Option 1: Disable tools entirely** (Quick)
- Remove all tools from the LLM call
- App becomes voice assistant only (no actions)

**Option 2: Implement proper tool execution** (2-3 hours)
- Full OpenAI tool calling flow
- All 18 tools work correctly
- Multi-step tasks complete successfully

**Option 3: Hybrid approach** (1 hour)
- Keep only simple single-shot tools
- Remove complex multi-step tools
- Implement basic execution for 3-4 key tools

---

**Current status:** Tools are neutered but app won't crash. Need proper fix for full functionality.
