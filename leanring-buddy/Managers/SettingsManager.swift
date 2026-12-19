//
//  SettingsManager.swift
//  leanring-buddy
//
//  Manages app settings: loads provider config, persists user preferences, handles Keychain
//

import Foundation
import Combine

// MARK: - Notification Names

extension Notification.Name {
    static let settingsDidChange = Notification.Name("settingsDidChange")
}

@MainActor
class SettingsManager: ObservableObject {
    static let shared = SettingsManager()

    // Published settings
    @Published var language: AppLanguage
    @Published var llmProvider: String
    @Published var asrProvider: String
    @Published var ttsProvider: String

    // Provider configurations loaded from Providers.json
    private(set) var providerConfig: ProviderConfiguration?

    private let defaults = UserDefaults.standard
    private let keychain = KeychainHelper.shared

    // UserDefaults keys
    private enum Keys {
        static let language = "app.language"
        static let llmProvider = "provider.llm"
        static let asrProvider = "provider.asr"
        static let ttsProvider = "provider.tts"
        static let llmModel = "model.llm"
        static let asrModel = "model.asr"
        static let ttsModel = "model.tts"
        static let llmBaseURL = "baseurl.llm"
        static let asrBaseURL = "baseurl.asr"
        static let ttsBaseURL = "baseurl.tts"
        static let configVersion = "config.version"
    }

    // Keychain accounts
    private enum KeychainAccounts {
        static let apiyiKey = "apiyi.apikey"
        static let claudeKey = "claude.apikey"
        static let elevenLabsKey = "elevenlabs.apikey"
        static let assemblyAIKey = "assemblyai.apikey"
    }

    init() {
        // Load provider config from JSON
        self.providerConfig = Self.loadProviderConfig()

        // Check if we need to migrate to new config version
        let currentConfigVersion = providerConfig?.version ?? "1.0"
        let savedConfigVersion = defaults.string(forKey: Keys.configVersion)

        let needsMigration = savedConfigVersion != currentConfigVersion

        // Load user preferences or use defaults from config
        let defaultLang = providerConfig?.defaults.language ?? "english"
        self.language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? defaultLang) ?? .english

        if needsMigration {
            // Force reset to new defaults from Providers.json
            self.llmProvider = providerConfig?.defaults.llm ?? "apiyi_qwen"
            self.asrProvider = providerConfig?.defaults.asr ?? "elevenlabs_realtime"
            self.ttsProvider = providerConfig?.defaults.tts ?? "elevenlabs"

            // Save the new defaults
            defaults.set(llmProvider, forKey: Keys.llmProvider)
            defaults.set(asrProvider, forKey: Keys.asrProvider)
            defaults.set(ttsProvider, forKey: Keys.ttsProvider)
            defaults.set(currentConfigVersion, forKey: Keys.configVersion)

            print("🔄 Migrated to config version \(currentConfigVersion): ASR=\(asrProvider), TTS=\(ttsProvider)")
        } else {
            self.llmProvider = defaults.string(forKey: Keys.llmProvider) ?? providerConfig?.defaults.llm ?? "apiyi_qwen"
            self.asrProvider = defaults.string(forKey: Keys.asrProvider) ?? providerConfig?.defaults.asr ?? "elevenlabs_realtime"
            self.ttsProvider = defaults.string(forKey: Keys.ttsProvider) ?? providerConfig?.defaults.tts ?? "elevenlabs"

            print("🔧 SettingsManager initialized: ASR=\(asrProvider), TTS=\(ttsProvider)")
        }
    }

    // Reload settings from UserDefaults (useful when changed externally)
    func reloadFromUserDefaults() {
        let defaultLang = providerConfig?.defaults.language ?? "english"
        language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? defaultLang) ?? .english
        llmProvider = defaults.string(forKey: Keys.llmProvider) ?? providerConfig?.defaults.llm ?? "apiyi_qwen"
        asrProvider = defaults.string(forKey: Keys.asrProvider) ?? providerConfig?.defaults.asr ?? "elevenlabs_realtime"
        ttsProvider = defaults.string(forKey: Keys.ttsProvider) ?? providerConfig?.defaults.tts ?? "elevenlabs"

        print("🔄 SettingsManager reloaded: ASR=\(asrProvider), TTS=\(ttsProvider)")
    }

    // MARK: - Config Loading

    private static func loadProviderConfig() -> ProviderConfiguration? {
        // Try loading from bundle (try root first, then Config subdirectory)
        var url = Bundle.main.url(forResource: "Providers", withExtension: "json")
        if url == nil {
            url = Bundle.main.url(forResource: "Providers", withExtension: "json", subdirectory: "Config")
        }

        var data: Data?
        if let url = url {
            data = try? Data(contentsOf: url)
            print("📄 Found Providers.json in bundle at: \(url.path)")
        }

        // If file not found in bundle, use embedded fallback
        if data == nil {
            print("⚠️ Providers.json not found in bundle, using embedded fallback")
            data = providersJSONFallback.data(using: .utf8)
        }

        guard let data = data,
              let config = try? JSONDecoder().decode(ProviderConfiguration.self, from: data) else {
            print("❌ Failed to decode Providers.json")
            return nil
        }

        print("✅ Loaded provider configuration successfully")
        return config
    }

    // Embedded fallback config in case JSON file isn't in bundle
    private static let providersJSONFallback = """
{
  "providers": {
    "llm": {
      "apiyi_qwen": {
        "name": "APIYI Qwen4-Max",
        "type": "apiyi_qwen",
        "baseURL": "https://api.openai.com",
        "model": "claude-opus-5-5"
      }
    },
    "asr": {
      "elevenlabs_realtime": {
        "name": "ElevenLabs Scribe v3 Live",
        "type": "elevenlabs_realtime",
        "baseURL": "wss://api.elevenlabs.io/v1/convai/conversation",
        "model": "scribe_v3_live"
      },
      "apiyi_realtime": {
        "name": "APIYI Qwen Realtime",
        "type": "apiyi_realtime",
        "baseURL": "wss://api.bailian.chat.aliyuncs.com/v1/chat",
        "model": "qwen3.5-omni-flash-realtime",
        "protocol": "bailian"
      }
    },
    "tts": {
      "elevenlabs": {
        "name": "ElevenLabs",
        "type": "elevenlabs",
        "baseURL": "https://api.elevenlabs.io/v1/text-to-speech",
        "model": "eleven_turbo_v2_5",
        "voices": {
          "english": "21m00Tcm4TlvDq8ikWAM",
          "cantonese": "21m00Tcm4TlvDq8ikWAM",
          "mandarin": "21m00Tcm4TlvDq8ikWAM"
        }
      },
      "apiyi_realtime": {
        "name": "APIYI Qwen Realtime",
        "type": "apiyi_realtime",
        "baseURL": "wss://api.bailian.chat.aliyuncs.com/v1/chat",
        "model": "qwen3.5-omni-flash-realtime",
        "protocol": "bailian"
      }
    }
  },
  "defaults": {
    "llm": "apiyi_qwen",
    "asr": "elevenlabs_realtime",
    "tts": "elevenlabs",
    "language": "english"
  },
  "languages": {
    "english": {
      "code": "en-US",
      "displayName": "English",
      "voices": { "tts": "nova" }
    }
  }
}
"""

    // MARK: - Language Management

    func setLanguage(_ language: AppLanguage) {
        self.language = language
        defaults.set(language.rawValue, forKey: Keys.language)
    }

    // MARK: - Provider Selection

    func setLLMProvider(_ providerKey: String) {
        self.llmProvider = providerKey
        defaults.set(providerKey, forKey: Keys.llmProvider)
    }

    func setASRProvider(_ providerKey: String) {
        self.asrProvider = providerKey
        defaults.set(providerKey, forKey: Keys.asrProvider)
    }

    func setTTSProvider(_ providerKey: String) {
        self.ttsProvider = providerKey
        defaults.set(providerKey, forKey: Keys.ttsProvider)
    }

    // MARK: - API Key Management

    func saveAPIKey(_ key: String, for provider: String) throws {
        let account = keychainAccount(for: provider)
        try keychain.save(key: key, forAccount: account)
    }

    func getAPIKey(for provider: String) -> String? {
        let account = keychainAccount(for: provider)
        return try? keychain.retrieve(forAccount: account)
    }

    func hasAPIKey(for provider: String) -> Bool {
        let account = keychainAccount(for: provider)
        return keychain.exists(forAccount: account)
    }

    private func keychainAccount(for provider: String) -> String {
        switch provider {
        case "openai_compatible":
            return KeychainAccounts.apiyiKey
        case "claude":
            return KeychainAccounts.claudeKey
        case "elevenlabs", "elevenlabs_scribe":
            return KeychainAccounts.elevenLabsKey
        case "assemblyai":
            return KeychainAccounts.assemblyAIKey
        default:
            return "custom.\(provider)"
        }
    }

    // MARK: - Model & URL Overrides

    func getLLMModel() -> String {
        return defaults.string(forKey: Keys.llmModel) ??
               providerConfig?.providers.llm[llmProvider]?.defaultModel ?? "qwen4-max"
    }

    func setLLMModel(_ model: String) {
        defaults.set(model, forKey: Keys.llmModel)
    }

    func getASRModel() -> String {
        return defaults.string(forKey: Keys.asrModel) ??
               providerConfig?.providers.asr[asrProvider]?.defaultModel ?? "qwen3.5-omni-flash-realtime"
    }

    func setASRModel(_ model: String) {
        defaults.set(model, forKey: Keys.asrModel)
    }

    func getTTSModel() -> String {
        return defaults.string(forKey: Keys.ttsModel) ??
               providerConfig?.providers.tts[ttsProvider]?.defaultModel ?? "qwen3.5-omni-flash-realtime"
    }

    func setTTSModel(_ model: String) {
        defaults.set(model, forKey: Keys.ttsModel)
    }

    func getLLMBaseURL() -> String {
        return defaults.string(forKey: Keys.llmBaseURL) ??
               providerConfig?.providers.llm[llmProvider]?.baseURL ?? "https://api.apiyi.com/v1"
    }

    func setLLMBaseURL(_ url: String) {
        defaults.set(url, forKey: Keys.llmBaseURL)
    }

    func getASRBaseURL() -> String {
        return defaults.string(forKey: Keys.asrBaseURL) ??
               providerConfig?.providers.asr[asrProvider]?.baseURL ?? "wss://api.apiyi.com/v1/realtime"
    }

    func setASRBaseURL(_ url: String) {
        defaults.set(url, forKey: Keys.asrBaseURL)
    }

    func getTTSBaseURL() -> String {
        return defaults.string(forKey: Keys.ttsBaseURL) ??
               providerConfig?.providers.tts[ttsProvider]?.baseURL ?? "wss://api.apiyi.com/v1/realtime"
    }

    func setTTSBaseURL(_ url: String) {
        defaults.set(url, forKey: Keys.ttsBaseURL)
    }

    // MARK: - Convenience Methods for LLM Configuration

    /// Get current LLM configuration (baseURL, model, apiKey)
    func getLLMConfig() -> (baseURL: String, model: String, apiKey: String?) {
        let baseURL = getLLMBaseURL()
        let model = getLLMModel()
        let apiKey = getAPIKey(for: llmProvider)
        return (baseURL, model, apiKey)
    }

    /// Update LLM configuration and notify observers
    func updateLLMConfig(baseURL: String, model: String, apiKey: String) {
        // Normalize URL (remove trailing slash)
        let normalizedURL = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        // Update settings
        setLLMBaseURL(normalizedURL)
        setLLMModel(model.trimmingCharacters(in: .whitespaces))

        // Update API key in Keychain
        try? saveAPIKey(apiKey.trimmingCharacters(in: .whitespaces), for: llmProvider)

        // Notify that settings changed
        NotificationCenter.default.post(name: .settingsDidChange, object: nil)

        print("✅ LLM configuration updated: \(normalizedURL), model: \(model)")
    }

    // MARK: - Client Factory Methods

    func createLLMClient() -> LLMClient {
        let baseURL = getLLMBaseURL()
        let model = getLLMModel()
        let apiKey = getAPIKey(for: llmProvider) ?? ""

        switch llmProvider {
        case "openai_compatible":
            return OpenAICompatibleLLMClient(baseURL: baseURL, model: model, apiKey: apiKey, language: language)
        case "claude":
            return ClaudeAPIClient(baseURL: baseURL, model: model, apiKey: apiKey, language: language)
        default:
            // Generic OpenAI-compatible client
            return OpenAICompatibleLLMClient(baseURL: baseURL, model: model, apiKey: apiKey, language: language)
        }
    }

    func createASRProvider() -> BuddyTranscriptionProvider {
        _ = getASRBaseURL() // Reserved for future provider configurations
        _ = getASRModel() // Reserved for future provider configurations
        let apiKey = getAPIKey(for: asrProvider) ?? ""

        guard providerConfig?.providers.asr[asrProvider] != nil else {
            // Fallback to Apple Speech
            return AppleSpeechTranscriptionProvider()
        }

        switch asrProvider {
        case "elevenlabs_scribe":
            print("🎤 Creating ElevenLabs Scribe ASR (batch): language=\(language.rawValue)")
            return ElevenLabsScribeBatchProvider(apiKey: apiKey, language: language)
        case "assemblyai":
            return AssemblyAIStreamingTranscriptionProvider()
        case "apple":
            return AppleSpeechTranscriptionProvider()
        default:
            return AppleSpeechTranscriptionProvider()
        }
    }

    func createTTSClient() -> TTSClient {
        _ = getTTSBaseURL() // Reserved for future provider configurations
        let model = getTTSModel()
        let apiKey = getAPIKey(for: ttsProvider) ?? ""

        guard let config = providerConfig?.providers.tts[ttsProvider] else {
            // Fallback
            return ElevenLabsTTSClient()
        }

        switch ttsProvider {
        case "elevenlabs":
            let voice = config.voices?[language.rawValue] ?? "21m00Tcm4TlvDq8ikWAM" // Rachel (multilingual)
            print("🔊 Creating ElevenLabs TTS client: language=\(language.rawValue), voice=\(voice)")
            return ElevenLabsTTSClient(apiKey: apiKey, voiceId: voice, model: model)
        default:
            return ElevenLabsTTSClient()
        }
    }

    // MARK: - Reset to Defaults

    func resetToDefaults() {
        guard let config = providerConfig else { return }

        setLanguage(AppLanguage(rawValue: config.defaults.language) ?? .english)
        setLLMProvider(config.defaults.llm)
        setASRProvider(config.defaults.asr)
        setTTSProvider(config.defaults.tts)

        // Clear overrides
        defaults.removeObject(forKey: Keys.llmModel)
        defaults.removeObject(forKey: Keys.asrModel)
        defaults.removeObject(forKey: Keys.ttsModel)
        defaults.removeObject(forKey: Keys.llmBaseURL)
        defaults.removeObject(forKey: Keys.asrBaseURL)
        defaults.removeObject(forKey: Keys.ttsBaseURL)

        // Update config version
        defaults.set(config.version, forKey: Keys.configVersion)
    }
}

// MARK: - Configuration Models

struct ProviderConfiguration: Codable {
    let version: String
    let providers: Providers
    let defaults: Defaults
    let languages: [String: LanguageInfo]

    struct Providers: Codable {
        let llm: [String: LLMProviderInfo]
        let asr: [String: ASRProviderInfo]
        let tts: [String: TTSProviderInfo]
    }

    struct LLMProviderInfo: Codable {
        let name: String
        let baseURL: String
        let defaultModel: String
        let supportsStreaming: Bool
        let supportsVision: Bool
        let reasoningEffort: String?
    }

    struct ASRProviderInfo: Codable {
        let name: String
        let baseURL: String?
        let defaultModel: String
        let `protocol`: String?
        let streaming: Bool
        let sampleRate: Int?
    }

    struct TTSProviderInfo: Codable {
        let name: String
        let baseURL: String?
        let defaultModel: String
        let `protocol`: String?
        let sampleRate: Int
        let voices: [String: String]?
    }

    struct Defaults: Codable {
        let llm: String
        let asr: String
        let tts: String
        let language: String
    }

    struct LanguageInfo: Codable {
        let code: String
        let displayName: String
    }
}

// MARK: - Language Enum

enum AppLanguage: String, Codable, CaseIterable {
    case english = "english"
    case cantonese = "cantonese"
    case mandarin = "mandarin"

    var displayName: String {
        switch self {
        case .english: return "English"
        case .cantonese: return "廣東話"
        case .mandarin: return "普通话"
        }
    }

    var languageCode: String {
        switch self {
        case .english: return "en-US"
        case .cantonese: return "yue-HK"
        case .mandarin: return "zh-CN"
        }
    }
}

// MARK: - Realtime Protocol Enum

enum RealtimeProtocol {
    case realtimeGA   // OpenAI Realtime GA protocol
    case baiLian      // 阿里云百炼协议
}
