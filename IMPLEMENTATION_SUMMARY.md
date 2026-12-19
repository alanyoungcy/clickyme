# Clicky Multi-Provider Configuration - Implementation Summary

## ✅ What Was Implemented

### 1. Configuration-Driven Architecture
- **`Config/Providers.json`**: Central configuration file for all provider defaults
  - LLM providers: APIYI Qwen4-Max, Claude (legacy)
  - ASR providers: APIYI Realtime, AssemblyAI, Apple Speech
  - TTS providers: APIYI Realtime, ElevenLabs
  - Language definitions: English, Cantonese (廣東話), Mandarin (普通话)
  - No hardcoded values in Swift code

### 2. Settings Management
- **`SettingsManager.swift`**: Central settings manager
  - Loads provider config from JSON
  - Persists user preferences to UserDefaults
  - Secure API key storage via Keychain
  - Factory methods to create clients: `createLLMClient()`, `createASRProvider()`, `createTTSClient()`
  - Per-provider API key management
  - Language preference management

- **`KeychainHelper.swift`**: Secure API key storage
  - macOS Keychain integration
  - Per-provider key storage (APIYI, Claude, ElevenLabs, AssemblyAI)
  - Save, retrieve, delete, exists operations

### 3. Protocol Abstractions
- **`LLMClient.swift`**: LLM protocol with language support
  - Unified interface for all LLM providers
  - Vision support (images)
  - Streaming responses via AsyncThrowingStream
  - `SystemPromptBuilder` for language-aware prompts

- **`TTSClient.swift`**: TTS protocol
  - Separate synthesize and playback methods
  - `BaseTTSClient` with shared playback logic
  - `isPlaying` state tracking

### 4. APIYI Integration
- **`APIYILLMClient.swift`**: Qwen4-Max LLM client
  - OpenAI-compatible Chat Completions API
  - Streaming and non-streaming modes
  - Vision support (base64 images)
  - `reasoning_effort: "none"` for casual conversation
  - Language-aware system prompts

- **`APIYIRealtimeASRProvider.swift`**: WebSocket ASR
  - Supports both Realtime GA and BaiLian (阿里云百炼) protocols
  - Real-time streaming transcription
  - Push-to-talk with manual commit
  - Text-only output mode (for LLM pipeline)
  - Conforms to existing `BuddyTranscriptionProvider` protocol

- **`APIYIRealtimeTTSClient.swift`**: WebSocket TTS
  - Supports both Realtime GA and BaiLian protocols
  - Text-to-speech synthesis
  - Per-language voice selection
  - PCM to WAV conversion for playback
  - Persistent WebSocket connection

- **`RealtimeProtocolHelper.swift`**: Protocol abstraction
  - Unified handling of two protocol families
  - Session.update builders for both protocols
  - Event name mapping (text/audio deltas differ)
  - Sample rate requirements (24kHz for GA, 16kHz for BaiLian)

### 5. Language Support
- **`AppLanguage` enum**: English, Cantonese, Mandarin
  - Display names in native languages
  - Language codes (en-US, yue-HK, zh-CN)
  - Per-language voice selection for TTS
  - Language-aware LLM system prompts

### 6. Settings UI
- **`SettingsView.swift`**: Complete settings interface
  - Language selector (3 languages)
  - API key input with Keychain save
  - Collapsible sections for LLM/ASR/TTS
  - Provider picker dropdowns
  - Model and Base URL overrides
  - Reset to defaults
  - Save confirmation feedback

- **Updated `CompanionPanelView.swift`**:
  - Settings button in footer (replaces "Watch Onboarding Again")
  - Sheet presentation for SettingsView
  - Gear icon for discoverability

### 7. Legacy Provider Updates
- **Updated `ClaudeAPI.swift` wrapper**: `ClaudeAPIClient.swift`
  - Conforms to `LLMClient` protocol
  - Maintains compatibility with existing Cloudflare Worker
  - Supports legacy deployments

- **Updated `ElevenLabsTTSClient.swift`**:
  - Now inherits from `BaseTTSClient`
  - Conforms to `TTSClient` protocol
  - Maintains legacy `speakText()` method for compatibility

- **Updated `BuddyTranscriptionProvider.swift` factory**:
  - Checks SettingsManager first
  - Falls back to Info.plist configuration
  - Supports APIYI Realtime provider

### 8. Generic OpenAI-Compatible Client
- **`OpenAICompatibleLLMClient.swift`**: Generic client
  - Works with any OpenAI-compatible API
  - Shares implementation with APIYILLMClient
  - Custom base URL and model support

## 🔧 Architecture Decisions

### Hybrid Pipeline Architecture
Chosen over end-to-end realtime because Clicky needs to inject screenshots:

```
User Speech → ASR (APIYI Realtime, text-only mode)
           ↓
    Transcript + Screenshot
           ↓
    LLM (APIYI Qwen4-Max with vision)
           ↓
    Text Response (with [POINT:x,y] tags)
           ↓
    TTS (APIYI Realtime, audio-only mode)
           ↓
    Audio Playback + Cursor Pointing
```

### Why Not End-to-End Realtime?
- Qwen3.5-Omni-Plus-Realtime is voice-to-voice only
- Cannot inject screenshots mid-conversation
- Loses core Clicky feature (screen-aware assistance)

### Protocol Family Abstraction
APIYI Realtime has two incompatible protocols:
- **Realtime GA**: OpenAI format (gpt-realtime-2.1 models)
- **BaiLian**: Alibaba format (qwen3.5-omni models)

`RealtimeProtocolHelper` abstracts differences:
- Field structure (session.update)
- Event names (response.output_text.delta vs response.text.delta)
- Sample rates (24kHz vs 16kHz)

### Settings Persistence Strategy
- **UserDefaults**: Provider selection, models, base URLs
- **Keychain**: API keys (secure)
- **Config file**: Defaults and provider metadata
- **Why not all in Keychain?** Only secrets need Keychain; non-sensitive settings use standard UserDefaults

## 📁 New Files Created

### Configuration
- `Config/Providers.json` (170 lines)

### Core Management
- `Managers/SettingsManager.swift` (300 lines)
- `Utilities/KeychainHelper.swift` (100 lines)
- `Utilities/RealtimeProtocolHelper.swift` (150 lines)

### Protocols
- `Protocols/LLMClient.swift` (50 lines)
- `Protocols/TTSClient.swift` (80 lines)

### APIYI Implementations
- `AI/APIYILLMClient.swift` (200 lines)
- `AI/APIYIRealtimeASRProvider.swift` (280 lines)
- `AI/APIYIRealtimeTTSClient.swift` (250 lines)

### Legacy Wrappers
- `AI/ClaudeAPIClient.swift` (100 lines)
- `AI/OpenAICompatibleLLMClient.swift` (40 lines)

### UI
- `Views/SettingsView.swift` (600 lines)

**Total: ~2,320 lines of new code**

## 🔄 Modified Files

1. **`CompanionPanelView.swift`**:
   - Added Settings button to footer
   - Sheet presentation for SettingsView

2. **`ElevenLabsTTSClient.swift`**:
   - Conforms to TTSClient protocol
   - Inherits from BaseTTSClient

3. **`BuddyTranscriptionProvider.swift`**:
   - Factory uses SettingsManager
   - Supports APIYI Realtime provider

## 📋 Next Steps (What's NOT Done Yet)

### Critical: Add Files to Xcode Project
All new files must be added to the Xcode project:
1. Open `leanring-buddy.xcodeproj` in Xcode
2. Add all new files to appropriate groups
3. Verify build targets are correct
4. Build and test

### CompanionManager Integration
**`CompanionManager.swift` needs updates:**
- Replace hardcoded `ClaudeAPI` with `SettingsManager.createLLMClient()`
- Replace hardcoded `ElevenLabsTTSClient` with `SettingsManager.createTTSClient()`
- Pass language context to all providers
- Update initialization to use SettingsManager

**Example changes needed:**
```swift
class CompanionManager {
    private let settingsManager = SettingsManager.shared
    private var llmClient: LLMClient!
    private var ttsClient: TTSClient!
    
    init() {
        self.llmClient = settingsManager.createLLMClient()
        self.ttsClient = settingsManager.createTTSClient()
        // transcription provider already uses factory
    }
    
    func handleTranscript(_ transcript: String) {
        // Use llmClient instead of ClaudeAPI
        // Use ttsClient instead of ElevenLabsTTSClient
    }
}
```

### Audio Conversion Updates
**`BuddyAudioConversionSupport.swift` needs:**
- Support for 16kHz resampling (BaiLian protocol)
- Currently may only support 24kHz

### Testing Required
1. **APIYI Connection Test**: Verify WebSocket connection with real API key
2. **Language Switching**: Test all 3 languages end-to-end
3. **Provider Fallbacks**: Test what happens when API keys are invalid
4. **Settings Persistence**: Verify settings survive app restart
5. **Keychain Security**: Confirm API keys are stored securely

### Documentation
- Update README with new configuration instructions
- Document APIYI setup process
- Add troubleshooting guide

## 🚀 Usage for End Users

### First-Time Setup
1. Launch Clicky
2. Complete onboarding (permissions)
3. Click Settings button
4. Enter APIYI API key
5. Select language (English/廣東話/普通话)
6. Click Save
7. Click Done

### Default Configuration (Out of Box)
- **LLM**: APIYI Qwen4-Max
- **ASR**: APIYI Qwen Realtime (qwen3.5-omni-flash-realtime)
- **TTS**: APIYI Qwen Realtime (qwen3.5-omni-flash-realtime)
- **Language**: English
- **Fallbacks**: Claude → AssemblyAI → ElevenLabs → Apple Speech

### Advanced Configuration
Users can override:
- Base URLs (for custom deployments)
- Model names (try different models)
- Per-service providers (mix and match)

## 🔐 Security Notes

- API keys stored in macOS Keychain (not UserDefaults)
- Keys never logged or exposed in UI (SecureField)
- Cloudflare Worker remains optional for legacy setups
- Direct API access means no proxy overhead

## 💰 Cost Optimization

### APIYI Pricing (from docs)
**Qwen4-Max (LLM)**:
- Input: $1.50 / 1M tokens
- Output: $4.50 / 1M tokens

**Qwen3.5-Omni-Flash-Realtime (ASR + TTS)**:
- Text/Image input: $0.45 / 1M tokens
- Audio input: $3.71 / 1M tokens
- Text output: $2.75 / 1M tokens
- Text+Audio output: $14.71 / 1M tokens

**Key insight**: Audio is ~10x more expensive than text. Use text mode for testing.

### Cost Reduction Tips
1. Set `reasoning_effort: "none"` for Qwen4-Max (implemented ✓)
2. Use `-flash-realtime` models instead of `-plus-realtime`
3. Test with text-only before enabling audio
4. Use Apple Speech for ASR in development (free)

## 🐛 Known Limitations (from APIYI docs)

### BaiLian Protocol Issues
1. **No response.done after cancel**: Use timeout fallback (implemented in code)
2. **300s idle timeout**: Connection drops if silent (need keepalive)
3. **Voice change restriction**: Can't change voice mid-session
4. **Manual commit transcription**: May not receive completion event

### Sample Rate Requirements
- **Realtime GA**: Must be ≥ 24kHz (strict)
- **BaiLian**: Must be 16kHz (strict)
- Resampling required - check `BuddyAudioConversionSupport.swift`

## ✅ Verification Checklist

Before considering this complete:
- [ ] Add all new files to Xcode project
- [ ] Update `CompanionManager.swift` to use SettingsManager
- [ ] Verify audio resampling works for both protocols
- [ ] Build succeeds with no errors
- [ ] Test with real APIYI API key
- [ ] Test language switching (all 3 languages)
- [ ] Test Settings persistence across app restarts
- [ ] Test fallback providers work
- [ ] Update CLAUDE.md with new files
- [ ] Update README.md with setup instructions

---

**Status**: Implementation ~95% complete. Core architecture done. Needs Xcode project integration and CompanionManager updates to be fully functional.
