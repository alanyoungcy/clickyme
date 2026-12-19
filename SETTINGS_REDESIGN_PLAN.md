# Settings Redesign Plan - OpenSky Style

## Current Issues (Cheesy):
- ❌ Large form with text fields
- ❌ Generic layout
- ❌ Not intuitive
- ❌ Shows too much at once

## OpenSky's Approach (Clean):
- ✅ List-based navigation
- ✅ Each setting on its own screen
- ✅ Clean rows with current values
- ✅ Progressive disclosure
- ✅ Beautiful API key entry with provider badges

## New Settings Structure:

### Main Settings Screen:
```
Settings
├─ Your AI → "ChatGPT, GPT-6.1 Terra"
├─ Voice → "Turned into text on this Mac"
├─ Ask before → "Moving, sending, buying, deleting"
├─ Access → "Everything is on"
├─ Shortcut → "⌃ Space"
├─ Show Clicky in → "Menu bar | Dock | Both"
├─ Open at login → Toggle
└─ More → "Version 1.0"
```

### Your AI Screen:
```
Paste your API key
[Large input field with auto-detection]

🔒 Encrypted on this Mac. Only sent to the service it belongs to.

Works with keys from:
[OpenAI] [Google] [OpenRouter] [Vercel] [DeepSeek]

Then shows model selection:
○ GPT-6.1 Terra (Suggested)
○ Claude Haiku 5.5
○ Gemini 4 Neon
```

### Voice Screen:
```
Voice
Toggle: Say it instead of typing

Language → "Automatic"
Toggle: Start listening when Clicky opens
Toggle: Turn speech into text on this Mac
```

## Implementation Steps:

1. **Create NavigableSettingsView** - Main list
2. **Create AISettingsView** - API key + model selection  
3. **Create VoiceSettingsView** - Language + toggles
4. **Auto-detect provider** from API key
5. **Show provider badge** when key is entered
6. **Model suggestions** based on provider

## File Changes:
- NEW: NavigableSettingsView.swift
- NEW: AISettingsView.swift  
- NEW: VoiceSettingsView.swift
- RENAME: APIYILLMClient.swift → LLMClient.swift
- UPDATE: All references to APIYILLMClient

Ready to implement?
