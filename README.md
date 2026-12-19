# Clicky - Open Source AI Companion

An AI teacher that lives as a buddy next to your cursor. It can see your screen, talk to you, and point at stuff. Built for macOS with native Swift.

![Clicky — an ai buddy that lives on your mac](clicky-demo.gif)

## 🎉 Get the Official App

The official app is **[HeyClicky](https://www.heyclicky.com/)** — available for Mac and Windows with the latest features.

- **Mac:** [Download HeyClicky for Mac](https://www.heyclicky.com/for-mac) (macOS 14.2+)
- **Windows:** [Download HeyClicky for Windows](https://www.heyclicky.com/for-windows)

This open-source version is for developers who want to hack on it, build custom features, or learn how it works. MIT licensed — do whatever you want with it.

---

## ✨ What's New in This Fork

This fork adds powerful new features for flexibility and ease of use:

### 🎛️ **Settings UI**
- Native macOS settings interface
- Configure LLM, ASR, and TTS providers in-app
- Secure API key storage in Keychain
- Live reload without app restart
- Test connections before saving

### 🌐 **OpenAI-Compatible LLM Support**
- Support for any OpenAI-compatible API (agiplan.dev, local models, etc.)
- Automatic model routing with `auto`, `auto-fast`, `auto-max`
- Vision support with screenshot context
- Streaming responses with SSE

### 🎤 **Enhanced Speech Recognition**
- ElevenLabs Scribe v3 batch transcription
- Multi-language support (Cantonese, English, etc.)
- Realtime and batch transcription modes
- AssemblyAI integration

### 🔧 **Developer Experience**
- Organized codebase (AI/, Managers/, Protocols/, Views/)
- Comprehensive debug logging
- JSON-based provider configuration
- Fixed 13+ Swift concurrency warnings
- Modern async/await patterns

---

## 🚀 Quick Start

### Two Setup Options

**Option A: Direct API Integration** (Recommended - Simpler)
- Configure API keys directly in the app via Settings UI
- No Cloudflare Worker needed
- Perfect for development and personal use

**Option B: Cloudflare Worker Proxy** (Original Method)
- API keys stored in Cloudflare Worker
- More secure for distributed apps
- Recommended for production deployments

---

## 📋 Prerequisites

### Common Requirements
- **macOS 14.2+** (for ScreenCaptureKit)
- **Xcode 15+**
- API keys from at least one of:
  - [agiplan.dev](https://agiplan.dev) (Recommended - supports multiple models)
  - [Anthropic](https://console.anthropic.com) (Claude)
  - [OpenAI](https://platform.openai.com)
  - [ElevenLabs](https://elevenlabs.io) (TTS + Transcription)
  - [AssemblyAI](https://www.assemblyai.com) (Transcription)

### For Worker Proxy Setup (Option B)
- **Node.js 18+**
- [Cloudflare](https://cloudflare.com) account (free tier works)

---

## 🎯 Setup: Direct API Integration (Recommended)

### 1. Clone and Open Project

```bash
git clone https://github.com/YOUR-USERNAME/clicky.git
cd clicky
open leanring-buddy.xcodeproj
```

### 2. Configure in Xcode

1. Select the `leanring-buddy` scheme
2. Set your signing team under **Signing & Capabilities**
3. Build and run (**Cmd + R**)

### 3. Configure via Settings UI

1. Click the **Clicky icon** in menu bar
2. Click **⚙️ Settings**
3. Configure your providers:

**LLM Configuration:**
- Base URL: `https://agiplan.dev/v1`
- Model: `auto-fast` (or `auto`, `auto-max`)
- API Key: Your agiplan.dev API key

**Speech Recognition:**
- Provider: ElevenLabs Scribe (Cantonese) or AssemblyAI
- API Key: Your ElevenLabs or AssemblyAI key

**Text-to-Speech:**
- Provider: ElevenLabs
- Voice ID: Your preferred voice ID
- API Key: Your ElevenLabs key

4. Click **Test Connection** to verify
5. Click **Save**

Done! Try push-to-talk with **Control + Option**.

---

## 🛠️ Setup: Worker Proxy (Original Method)

### 1. Set Up Cloudflare Worker

```bash
cd worker
npm install
```

Add your API keys as secrets:

```bash
npx wrangler secret put ANTHROPIC_API_KEY
npx wrangler secret put ASSEMBLYAI_API_KEY
npx wrangler secret put ELEVENLABS_API_KEY
```

Configure voice in `wrangler.toml`:

```toml
[vars]
ELEVENLABS_VOICE_ID = "your-voice-id-here"
```

Deploy:

```bash
npx wrangler deploy
```

Copy your Worker URL (e.g., `https://your-worker.workers.dev`)

### 2. Update Proxy URLs in Code

Replace `clicky-proxy` with your Worker URL:

```bash
grep -r "clicky-proxy" leanring-buddy/
```

Update in:
- `CompanionManager.swift`
- `AssemblyAIStreamingTranscriptionProvider.swift`

### 3. Build and Run

```bash
open leanring-buddy.xcodeproj
```

Build and run in Xcode (**Cmd + R**)

---

## 🔐 Permissions Required

The app will request these permissions on first launch:

- **Microphone** — Voice capture for push-to-talk
- **Accessibility** — Global keyboard shortcut (Control + Option)
- **Screen Recording** — Screenshot capture for visual context
- **Screen Content** — ScreenCaptureKit API access

Grant all permissions for full functionality.

---

## 🎮 Usage

### Push-to-Talk
1. Hold **Control + Option**
2. Speak your question or request
3. Release when done
4. Clicky transcribes, analyzes your screen, and responds

### Element Pointing
Clicky can point at UI elements! Just ask:
- "What's this button for?"
- "Read the first headline"
- "Explain this error message"

Clicky will fly to the element and explain it.

### Settings
Click **⚙️ Settings** to:
- Change LLM provider/model
- Switch transcription provider
- Update API keys
- Test connections

---

## 📁 Project Structure

```
leanring-buddy/                   # Swift source (typo intentional)
├── AI/                          # AI provider implementations
│   ├── APIYILLMClient.swift       # OpenAI-compatible LLM client
│   ├── ElevenLabsScribeBatchProvider.swift
│   ├── ElevenLabsRealtimeASRProvider.swift
│   └── ClaudeAPIClient.swift      # Direct Claude integration
├── Managers/
│   └── SettingsManager.swift      # Settings & provider management
├── ViewModels/
│   └── SettingsViewModel.swift    # Settings UI logic
├── Views/
│   └── SettingsView.swift         # Native settings interface
├── Protocols/
│   ├── LLMClient.swift            # LLM provider protocol
│   └── TTSClient.swift            # TTS provider protocol
├── Utilities/
│   ├── KeychainHelper.swift       # Secure key storage
│   └── RealtimeProtocolHelper.swift
├── Config/
│   └── Providers.json             # Provider configuration
├── CompanionManager.swift         # Central state machine
├── CompanionPanelView.swift       # Menu bar panel UI
├── OverlayWindow.swift            # Blue cursor overlay
└── BuddyDictationManager.swift    # Push-to-talk pipeline

worker/                          # Cloudflare Worker proxy (optional)
├── src/index.ts                   # Proxy routes
└── wrangler.toml                  # Worker config

CLAUDE.md                        # Full architecture guide
BUILD_GUIDE.md                   # Build troubleshooting
SETTINGS_IMPLEMENTATION.md       # Settings UI guide
```

---

## 🏗️ Architecture

### Core Components

**Menu Bar App**
- No dock icon, lives in menu bar
- Two `NSPanel` windows: control panel + transparent overlay
- Global keyboard shortcut for push-to-talk

**Voice Pipeline**
1. Push-to-talk captures audio
2. ElevenLabs Scribe or AssemblyAI transcribes
3. Screenshot captured via ScreenCaptureKit
4. LLM receives transcript + images
5. Response streamed back via SSE
6. ElevenLabs TTS plays audio response

**Element Pointing**
- LLM embeds `[POINT:x,y:label:screenN]` tags
- Overlay window animates cursor to coordinates
- Works across multiple monitors
- Returns to cursor after pointing

### Provider System

Flexible provider architecture supports:
- **LLM:** OpenAI-compatible APIs, Claude, local models
- **ASR:** ElevenLabs Scribe, AssemblyAI, Apple Speech
- **TTS:** ElevenLabs, Apple TTS (fallback)

Configuration via JSON + Settings UI for easy customization.

---

## 🔧 Development

### Using Claude Code

Fastest way to contribute:

```
Hi Claude,

I want to add [feature] to Clicky. Read CLAUDE.md and 
SETTINGS_IMPLEMENTATION.md, then help me implement it.
```

Claude Code knows the codebase and can walk you through changes.

### Local Development

**Run with live reload:**
```bash
# In Xcode: Cmd + R
# Make changes and rebuild
```

**Debug logging:**
- Look for `🎯`, `🎙️`, `🧠`, `🔊` prefixed logs in Console.app
- Request/response logging enabled by default

**Test API connections:**
- Use Settings UI → Test Connection
- Or manually via curl (see `SETTINGS_IMPLEMENTATION.md`)

---

## 🐛 Troubleshooting

### "LLM API error (400): upstream_rejected_request"

**Cause:** Using specific model names that require Prism routing

**Solution:** Use `auto`, `auto-fast`, or `auto-max` model names for agiplan.dev

### Empty transcriptions from ElevenLabs Scribe

**Cause:** API key not configured or invalid

**Solution:** 
1. Open Settings
2. Add valid ElevenLabs API key
3. Click Save
4. Restart app

### "Cannot find 'SettingsManager' in scope"

**Cause:** Files not added to Xcode project target

**Solution:**
1. Right-click file in Project Navigator
2. File Inspector → Target Membership
3. Check `leanring-buddy` target

### Build errors after pulling changes

**Solution:**
```bash
# Clean build folder
Cmd + Shift + K in Xcode

# Delete derived data
rm -rf ~/Library/Developer/Xcode/DerivedData

# Rebuild
Cmd + B
```

See `BUILD_GUIDE.md` for more troubleshooting.

---

## 📚 Documentation

- **CLAUDE.md** — Full architecture for AI agents
- **BUILD_GUIDE.md** — Build troubleshooting
- **SETTINGS_IMPLEMENTATION.md** — Settings UI guide
- **ALL_FIXES_APPLIED.md** — Bug fixes reference
- **ALL_WARNINGS_FIXED.md** — Warning resolutions

---

## 🤝 Contributing

PRs welcome! This is a learning project — experiment freely.

**Using Claude Code?** It already knows the codebase:

```
Read CLAUDE.md and help me implement [feature]
```

**Found a bug?** Open an issue or submit a PR.

**Want to chat?** DM [@farzatv](https://x.com/farzatv) on X.

---

## 📄 License

MIT License - see LICENSE file.

Do whatever you want with this code. Build something cool, start a company, make it yours.

---

## 🙏 Credits

**Original Creator:** [@farzatv](https://x.com/farzatv)

**This Fork Enhancements:**
- Settings UI implementation
- OpenAI-compatible LLM support
- Enhanced provider system
- Bug fixes and improvements

**Built With:**
- Swift + SwiftUI
- ScreenCaptureKit
- Anthropic Claude
- ElevenLabs
- AssemblyAI
- agiplan.dev

---

## 🔗 Links

- **Official App:** [heyclicky.com](https://www.heyclicky.com/)
- **Original Tweet:** [Demo video](https://x.com/FarzaTV/status/2041314633978659092)
- **Announcement:** [Open source notice](https://x.com/FarzaTV/status/2043402737828962489)

---

**Happy hacking!** 🚀
