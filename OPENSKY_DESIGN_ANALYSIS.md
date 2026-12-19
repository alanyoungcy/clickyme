# OpenSky Design Analysis - Complete Screen Breakdown

## Screen Categories (106 total screens)

### 1. Setup (8 screens)
- **Welcome** - Shows what app does before asking anything
- **Microphone permission** - Single button, clear explanation
- **Screen recording permission** - System dialog prompt
- **Choose your AI** - Main provider selection

### 2. Choose your AI (16 screens)
**Key insight:** Each provider gets its own flow
- ChatGPT login flow
- API key entry (with provider detection)
- Your own server setup
- Model selection per provider

**Design pattern:**
```
Paste your API key
[Large text field - auto-detects provider]

🔒 Encrypted on this Mac. Never sent to us.

Works with keys from:
[OpenAI] [Google] [OpenRouter] [Vercel] [DeepSeek]

[Detected provider shown with checkmark]

Then model selection:
○ GPT-6.1 Terra (Suggested)
  Sees your screen well, answers quickly
○ Claude Haiku 5.5
  The lowest cost of the three
○ Gemini 4 Neon
  Costs more than Terra
```

### 3. Permissions (5 screens)
- Two permissions overview
- Drag Opensky into list (macOS helper)
- Both permissions on
- Linux variants

### 4. Practice (5 screens)
- Try it out
- First question examples
- Success state

### 5. The Bar (11 screens)
**Main interface patterns:**
- Idle state: "Ask Opensky..."
- Listening state: Animated waveform
- Thinking state: Progress indicator
- Speaking state: Text display with stop button

### 6. Asking First (8 screens)
**Confirmation patterns:**
- Shows what will happen
- Preview of action
- Approve/Deny buttons
- Clear consequences

### 7. Settings (18 screens)
**Main settings structure:**
```
Settings
├─ Your AI → "ChatGPT, GPT-6.1 Terra"
├─ Voice → "Turned into text on this Mac"  
├─ Ask before → "Moving, sending, buying, deleting"
├─ Access → "Everything is on"
├─ Shortcut → "⌃ Space"
├─ Show Opensky in → "Menu bar | Dock | Both"
├─ Open at login → Toggle
└─ More → "Version 0.9"
```

Each row:
- Icon on left
- Title + current value
- Chevron on right
- Taps to dedicated screen

**Your AI screen:**
- API key field (large, secure)
- Provider badges (OpenAI, Google, etc.)
- Model selection with descriptions
- Each model shows cost/speed tradeoff

**Voice screen:**
- Toggle: Voice on/off
- Language picker (74 languages, searchable)
- Local transcription toggle
- Auto-start toggle

**Ask before screen:**
- Toggles for each category:
  - Moving files
  - Sending messages
  - Buying things
  - Deleting data
- Each with clear description

### 8. When Something is Off (14 screens)
**Error patterns:**
- Clear problem statement
- Specific fix instructions
- Link to help
- Fallback options

---

## Key Design Principles

### 1. **Progressive Disclosure**
- Don't show everything at once
- Each screen has ONE job
- Deep hierarchy, shallow screens

### 2. **Current Value Display**
- Every setting row shows current state
- "ChatGPT, GPT-6.1 Terra"
- "Turned into text on this Mac"
- Makes status instantly clear

### 3. **Provider-First Design**
- Auto-detect from API key
- Show provider badge immediately
- Suggest relevant models
- Provider-specific guidance

### 4. **Trust Signals**
- 🔒 "Encrypted on this Mac"
- "Never sent to us"
- "Only sent to [Provider]"
- Build trust explicitly

### 5. **Cost Transparency**
- Show relative costs
- "Lowest cost of the three"
- "Costs more than Terra"
- Help users make informed choices

### 6. **Action Previews**
- Show what will happen
- "This will delete 3 files"
- "Send message to John"
- Clear consequences

---

## Colors & Typography

### Color System:
- Background: Deep navy blue
- Cards: Slightly lighter blue
- Accent: Bright blue
- Text primary: White
- Text secondary: Light gray
- Success: Green
- Warning: Orange
- Error: Red

### Typography:
- Titles: 18-24pt, semibold
- Body: 14pt, regular
- Secondary: 12pt, regular
- Captions: 10pt, regular

### Spacing:
- Padding: 16-24pt
- Row height: 44-56pt
- Corner radius: 12pt
- Icon size: 20-24pt

---

## Screen Patterns to Implement

### Pattern 1: List Navigation Screen
```swift
VStack(spacing: 0) {
    ForEach(settings) { setting in
        NavigationLink(destination: setting.view) {
            HStack(spacing: 12) {
                Image(systemName: setting.icon)
                    .frame(width: 24)
                
                VStack(alignment: .leading) {
                    Text(setting.title)
                        .font(.body)
                    Text(setting.currentValue)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundColor(.tertiary)
            }
            .padding()
        }
        
        Divider()
    }
}
```

### Pattern 2: API Key Entry
```swift
VStack(spacing: 24) {
    Text("Paste your API key")
        .font(.title)
    
    TextField("Paste a key", text: $apiKey)
        .textFieldStyle(.roundedBorder)
        .font(.system(.body, design: .monospaced))
        .onChange(of: apiKey) { detectProvider($0) }
    
    HStack {
        Image(systemName: "lock.fill")
        Text("Encrypted on this Mac. Never sent to us.")
            .font(.caption)
    }
    
    Text("Works with keys from")
        .font(.caption)
    
    LazyVGrid(columns: 3) {
        ForEach(providers) { provider in
            ProviderBadge(provider: provider)
        }
    }
    
    if let detected = detectedProvider {
        HStack {
            Image(systemName: "checkmark.circle.fill")
            Text(detected.name)
        }
        .foregroundColor(.green)
    }
}
```

### Pattern 3: Model Selection
```swift
VStack(spacing: 12) {
    ForEach(models) { model in
        Button {
            selectedModel = model
        } label: {
            HStack {
                Image(systemName: selectedModel == model ? "circle.fill" : "circle")
                
                VStack(alignment: .leading) {
                    Text(model.name)
                        .font(.body)
                    Text(model.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if model.isSuggested {
                    Text("Suggested")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(4)
                }
            }
            .padding()
            .background(selectedModel == model ? Color.blue.opacity(0.1) : .clear)
            .cornerRadius(12)
        }
    }
}
```

---

## Implementation Priority for Clicky

### Phase 1: Settings Foundation (2 hours)
1. Create NavigationStack-based settings
2. Main list screen with current values
3. Each row taps to detail screen

### Phase 2: Your AI Screen (2 hours)
1. API key entry with auto-detection
2. Provider badges
3. Model selection with descriptions
4. Test connection

### Phase 3: Voice Screen (1 hour)
1. Language picker
2. Voice toggles
3. Provider selection

### Phase 4: Polish (1 hour)
1. Animations
2. Colors matching OpenSky
3. Trust signals
4. Error states

---

Ready to start implementing?
