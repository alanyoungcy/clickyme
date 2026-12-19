# Clicky Enhancement Plan

## Overview

Three major enhancements to improve Clicky's intelligence and accuracy:

1. **Context-Aware Intent Detection** - Distinguish between information requests (search) and action requests (execute)
2. **Improved Window Context** - Better identify which application/window the user is referring to
3. **Enhanced Multi-Window Management** - Track and reference multiple windows accurately

---

## Enhancement 1: Context-Aware Intent Detection

### Problem

Currently, Clicky doesn't distinguish between:
- **Information requests**: "what is React?" → Should search and explain
- **Action requests**: "open Safari" → Should execute immediately

User wants:
- Summary/explanation questions → Search for context first
- Action commands → Execute directly without searching

### Solution

Add intent classification to the system prompt to route requests appropriately.

#### Implementation Steps

1. **Update System Prompt** with intent classification instructions
   ```
   Before responding, classify the user's intent:
   
   INFORMATION REQUEST (search first):
   - "what is...", "explain...", "tell me about..."
   - "summarize...", "how does X work..."
   - Any question asking for factual information
   - When user explicitly says "search" or "look up"
   
   ACTION REQUEST (execute directly):
   - "open...", "launch...", "close..."
   - "click...", "type...", "scroll..."
   - "move window...", "resize..."
   - Any command to perform an action
   
   For INFORMATION: Use web_search tool, synthesize answer from results
   For ACTIONS: Use computer control tools directly
   ```

2. **Add Web Search Tool** to Clicky
   - Integrate web search capability (you already have `web_search` in tools)
   - Add to tool definitions when appropriate
   - Format results for natural speech

3. **Conditional Tool Selection**
   ```swift
   // In CompanionManager.swift
   let tools: [[String: Any]]?
   if isComputerControlEnabled {
       // For action-heavy contexts, prioritize computer control tools
       tools = ComputerControlTools.allTools + [webSearchTool]
   } else {
       // For information-only contexts, just search
       tools = [webSearchTool]
   }
   ```

4. **System Prompt Enhancement**
   ```
   when you need factual information not on screen:
   - use web_search tool to find current, accurate information
   - synthesize the results into a natural spoken response
   - cite sources briefly if relevant
   
   when user wants you to do something:
   - execute the action immediately using computer control tools
   - confirm what you did
   - no need to search unless you need clarification
   ```

#### Files to Modify

- `CompanionManager.swift` - Add web search tool, conditional tool selection
- System prompt - Add intent classification instructions
- `ComputerControlTools.swift` - Add web search tool definition

#### Testing

- "what is TypeScript?" → Should search and explain
- "open Safari" → Should launch directly
- "explain the error on screen" → Should look at screen, explain directly (no search)
- "what's the latest version of React?" → Should search for current info

---

## Enhancement 2: Improved Window Context

### Problem

Clicky doesn't always identify the correct application or window the user is referring to:
- Multiple windows of the same app open
- User says "this window" but Clicky doesn't know which one
- Ambiguous references like "close this"

### Solution

Enhanced context awareness using:
1. **Frontmost window detection** - Prioritize the active window
2. **Cursor position tracking** - Know which window the cursor is on
3. **Window metadata enrichment** - Include more context in screenshots
4. **Contextual references** - "this", "current", "here" map to active window

#### Implementation Steps

1. **Enhance Screenshot Metadata**
   
   Currently:
   ```
   Screen 1 (image dimensions: 2880x1800 pixels)
   ```
   
   Enhanced:
   ```
   Screen 1 (image dimensions: 2880x1800 pixels)
   - Cursor position: (1440, 900) [CENTER OF THIS SCREEN]
   - Active window: Safari (frontmost)
   - Window at cursor: Safari - Google Search
   - Other visible windows: Terminal (bottom-right), Xcode (left half)
   ```

2. **Add Window Context Capture**
   
   ```swift
   // In CompanionScreenCaptureUtility.swift
   
   struct EnhancedScreenCapture {
       let imageData: Data
       let label: String
       let screenshotWidthInPixels: Int
       let screenshotHeightInPixels: Int
       
       // NEW: Enhanced context
       let cursorPosition: CGPoint?
       let isCursorScreen: Bool
       let frontmostWindow: WindowInfo?
       let windowAtCursor: WindowInfo?
       let visibleWindows: [WindowInfo]
   }
   
   static func captureWithEnhancedContext() async throws -> [EnhancedScreenCapture] {
       // Capture screenshots
       let screenshots = try await captureAllScreensAsJPEG()
       
       // Get window context
       let allWindows = try await WindowHelper.shared.listWindows()
       let frontmost = try await getFrontmostWindow()
       let cursorPos = NSEvent.mouseLocation
       let windowAtCursor = try await WindowHelper.shared.getWindowAt(point: cursorPos)
       
       // Enrich each screenshot with context
       return screenshots.map { screenshot in
           EnhancedScreenCapture(
               imageData: screenshot.imageData,
               label: buildEnhancedLabel(screenshot, windows: allWindows, ...),
               cursorPosition: screenshot.isCursorScreen ? cursorPos : nil,
               ...
           )
       }
   }
   ```

3. **Update System Prompt with Context Instructions**
   
   ```
   window and application context:
   - when user says "this window", "current window", "here" → they mean the FRONTMOST window or window at cursor
   - prioritize the application and window marked as [FRONTMOST] or [CURSOR HERE]
   - when multiple windows of same app are visible, use window titles to disambiguate
   - if user says "the terminal window" and multiple terminals are open, use the frontmost one
   
   examples:
   - "close this window" + Safari is frontmost → close Safari window
   - "type hello in the terminal" + two terminals visible → use frontmost terminal
   - "click the button in this window" → look for button in frontmost window
   ```

4. **Add Contextual Window Selection**
   
   ```swift
   // In ComputerControlTools.swift
   
   // Helper to resolve window references
   private static func resolveWindow(
       query: String,  // e.g., "this", "current", "terminal"
       context: [WindowInfo],
       frontmost: WindowInfo?
   ) -> WindowInfo? {
       
       // Handle contextual references
       if query.lowercased().contains("this") || 
          query.lowercased().contains("current") ||
          query.lowercased().contains("here") {
           return frontmost
       }
       
       // Handle app name references
       return context.first { window in
           window.ownerName?.lowercased().contains(query.lowercased()) ?? false
       }
   }
   ```

5. **Add "Smart Window Selection" Tools**
   
   New tools:
   ```swift
   static let focusFrontmostTool: [String: Any] = [
       "name": "focus_current_window",
       "description": "Focus/interact with the window the user is currently looking at or referring to as 'this window'",
       "parameters": [:]
   ]
   
   static let closeCurrentWindowTool: [String: Any] = [
       "name": "close_current_window",
       "description": "Close the frontmost/active window the user is referring to",
       "parameters": [:]
   ]
   ```

#### Files to Modify

- `CompanionScreenCaptureUtility.swift` - Add enhanced context capture
- `WindowHelper.swift` - Add `getFrontmostWindow()` method
- `ComputerControlTools.swift` - Add contextual window tools
- `CompanionManager.swift` - Use enhanced capture in screenshot pipeline
- System prompt - Add window context instructions

#### Testing

- Open Safari, Terminal, and Xcode
- Say "close this window" with Safari frontmost → Should close Safari
- Say "type ls in the terminal" with Terminal in background → Should focus and type in Terminal
- Say "what's in this window" → Should describe frontmost window content
- Multiple Safari windows open, say "close this tab" → Should work in frontmost Safari window

---

## Enhancement 3: Enhanced Multi-Window Management

### Problem

Poor handling of multiple windows:
- Can't distinguish between multiple windows of the same app
- Doesn't track window state across interactions
- No concept of "last window I was working in"

### Solution

Add window state tracking and smarter multi-window tools.

#### Implementation Steps

1. **Window State Tracker**
   
   ```swift
   // New file: WindowStateTracker.swift
   
   @MainActor
   final class WindowStateTracker: ObservableObject {
       static let shared = WindowStateTracker()
       
       @Published private(set) var recentWindows: [WindowInfo] = []
       @Published private(set) var lastInteractedWindow: WindowInfo?
       
       private let maxHistory = 10
       
       func recordWindowInteraction(_ window: WindowInfo) {
           lastInteractedWindow = window
           
           // Add to recent windows (FIFO)
           if !recentWindows.contains(where: { $0.id == window.id }) {
               recentWindows.insert(window, at: 0)
               if recentWindows.count > maxHistory {
                   recentWindows.removeLast()
               }
           }
       }
       
       func getWindowByReference(_ reference: String) -> WindowInfo? {
           // "last window" → lastInteractedWindow
           // "previous window" → recentWindows[1]
           // "terminal window" → find by name
           
           if reference.contains("last") || reference.contains("previous") {
               return lastInteractedWindow
           }
           
           return recentWindows.first { window in
               window.ownerName?.lowercased().contains(reference.lowercased()) ?? false
           }
       }
   }
   ```

2. **Enhanced Window Tool Definitions**
   
   ```swift
   static let listWindowsEnhancedTool: [String: Any] = [
       "name": "list_windows",
       "description": "List all visible windows with enhanced context (frontmost, cursor position, recent interactions)",
       "parameters": [
           "type": "object",
           "properties": [
               "include_recent": [
                   "type": "boolean",
                   "description": "Include recently interacted windows in the response"
               ]
           ]
       ]
   ]
   
   static let switchToWindowTool: [String: Any] = [
       "name": "switch_to_window",
       "description": "Switch to a specific window by reference (e.g., 'terminal', 'last window', 'previous window')",
       "parameters": [
           "type": "object",
           "properties": [
               "reference": [
                   "type": "string",
                   "description": "Window reference: app name, 'last', 'previous', 'current', or specific window title"
               ]
           ],
           "required": ["reference"]
       ]
   ]
   ```

3. **Update Screenshot Labels with Window Context**
   
   ```swift
   // In buildEnhancedLabel()
   
   var label = "Screen \(screenIndex) (image dimensions: \(width)x\(height) pixels)\n"
   
   // Add window context
   label += "\nWindows visible on this screen:\n"
   for window in visibleWindows {
       let isFrontmost = window.id == frontmost?.id ? " [FRONTMOST]" : ""
       let isCursor = window.bounds.contains(cursorPos) ? " [CURSOR HERE]" : ""
       label += "  - \(window.ownerName ?? "Unknown"): \(window.title ?? "Untitled")\(isFrontmost)\(isCursor)\n"
   }
   
   if let recent = WindowStateTracker.shared.recentWindows.prefix(3), !recent.isEmpty {
       label += "\nRecently interacted windows:\n"
       for window in recent {
           label += "  - \(window.ownerName ?? "Unknown"): \(window.title ?? "Untitled")\n"
       }
   }
   ```

4. **Add Window Interaction Tracking**
   
   ```swift
   // In ComputerControlTools.handleToolCall
   
   case "focus_window":
       let windowID = CGWindowID(parameters["window_id"] as! Int)
       try await manager.focusWindow(id: windowID)
       
       // Track interaction
       if let window = try? await manager.listWindows().first(where: { $0.id == windowID }) {
           WindowStateTracker.shared.recordWindowInteraction(window)
       }
       
       return "Focused window \(windowID)"
   ```

5. **System Prompt Enhancement**
   
   ```
   multi-window awareness:
   - you can see which windows are visible and their positions
   - [FRONTMOST] marks the active window
   - [CURSOR HERE] marks where the user's cursor is
   - when user says "last window" or "previous window", use the recently interacted windows list
   - when multiple windows of same app: use window titles to disambiguate
   
   examples:
   - "switch to the terminal" + two terminals visible → use frontmost or most recently interacted
   - "go back to the last window" → switch to lastInteractedWindow
   - "what's in the other safari window" → describe the Safari window that's NOT frontmost
   ```

#### Files to Create

- `WindowStateTracker.swift` - New file for window state management

#### Files to Modify

- `ComputerControlTools.swift` - Add enhanced window tools, track interactions
- `CompanionScreenCaptureUtility.swift` - Include window context in labels
- `CompanionManager.swift` - Initialize WindowStateTracker
- System prompt - Add multi-window instructions

#### Testing

- Open 3 Safari windows, 2 Terminals, 1 Xcode
- Say "list all windows" → Should show detailed context
- Interact with Terminal, then say "go back to safari" → Should switch to last Safari window
- Say "close the other terminal" → Should close the Terminal that's NOT frontmost
- Say "what's in the terminal on the right?" → Should identify and describe correct window

---

## Implementation Priority

### Phase 1: Intent Detection (High Impact, Medium Effort)
**Estimated Time:** 2-3 hours

1. Add web search tool integration
2. Update system prompt with intent classification
3. Add conditional tool selection based on query type
4. Test information vs action requests

**Impact:** Users get accurate information + fast actions

### Phase 2: Window Context (High Impact, High Effort)
**Estimated Time:** 4-6 hours

1. Create EnhancedScreenCapture structure
2. Capture frontmost window and cursor context
3. Update screenshot labels with context
4. Add contextual window selection tools
5. Update system prompt with context instructions

**Impact:** Much better accuracy in multi-window scenarios

### Phase 3: Window State Tracking (Medium Impact, Medium Effort)
**Estimated Time:** 3-4 hours

1. Create WindowStateTracker
2. Add window interaction recording
3. Create enhanced window tools
4. Update system prompt with recent window awareness

**Impact:** "Last window" and "previous window" references work

---

## Success Metrics

After implementation, test these scenarios:

### Intent Detection
- ✅ "what is React?" → Searches and explains
- ✅ "open Safari" → Executes immediately
- ✅ "summarize this error" → Looks at screen, explains (no search)
- ✅ "what's the latest Node.js version?" → Searches for current info

### Window Context
- ✅ "close this window" with Safari frontmost → Closes Safari
- ✅ Multiple terminals, "type ls in terminal" → Types in correct one
- ✅ "what's in this window?" → Describes frontmost window accurately
- ✅ "move this window to the left" → Moves correct window

### Multi-Window Management
- ✅ "switch to the other Safari window" → Switches to non-frontmost Safari
- ✅ "go back to the last window I was using" → Switches to lastInteractedWindow
- ✅ "list all windows" → Shows detailed, contextual list
- ✅ "close the terminal on the right" → Closes correct terminal based on position

---

## Risk Assessment

### Low Risk
- Intent detection (additive, doesn't break existing)
- Window state tracking (optional feature)

### Medium Risk
- Enhanced screenshot capture (changes data structure, test thoroughly)
- Contextual window tools (need solid fallbacks)

### Mitigation
- Feature flags for each enhancement
- Extensive testing before full rollout
- Graceful degradation if context detection fails

---

## Rollout Plan

1. **Week 1**: Implement Phase 1 (Intent Detection)
   - Add web search tool
   - Update system prompt
   - Test thoroughly
   - Ship to beta users

2. **Week 2**: Implement Phase 2 (Window Context)
   - Enhanced capture
   - Update all dependent code
   - Test multi-window scenarios
   - Ship to beta users

3. **Week 3**: Implement Phase 3 (State Tracking)
   - WindowStateTracker
   - Enhanced tools
   - Full integration testing
   - Ship to production

4. **Week 4**: Monitor & Iterate
   - Collect user feedback
   - Fix bugs
   - Tune system prompt based on usage
   - Final polish

---

## Alternative Approaches Considered

### 1. ML-Based Intent Classification
**Pros:** More accurate, learns over time
**Cons:** Requires training data, adds complexity, latency
**Decision:** System prompt classification is good enough for now

### 2. Screen Recording for Context
**Pros:** Continuous awareness of window changes
**Cons:** Performance impact, privacy concerns, complexity
**Decision:** Snapshot-based approach is sufficient

### 3. macOS Accessibility API for Full UI Tree
**Pros:** Complete UI element awareness
**Cons:** Performance, complexity, limited by app accessibility support
**Decision:** Future enhancement, not needed for MVP

---

## Next Steps

**Choose your priority:**

1. **Start with Intent Detection** (fastest win, big user impact)
2. **Start with Window Context** (most complex, biggest accuracy improvement)
3. **Full implementation** (all three phases, 2-3 weeks)

Which would you like to implement first?
