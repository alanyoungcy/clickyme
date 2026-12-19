//
//  ElevenLabsRealtimeASRProvider.swift
//  leanring-buddy
//
//  ElevenLabs Scribe v3 Live (realtime speech-to-text)
//  Based on capco-threatdefend implementation with multi-language support
//

import Foundation
import AVFoundation

class ElevenLabsRealtimeASRProvider: BuddyTranscriptionProvider {
    private let apiKey: String
    private let language: AppLanguage

    var displayName: String {
        return "ElevenLabs Scribe"
    }

    var requiresSpeechRecognitionPermission: Bool {
        return false // Network-based, doesn't need local speech permission
    }

    var isConfigured: Bool {
        return !apiKey.isEmpty
    }

    var unavailableExplanation: String? {
        if apiKey.isEmpty {
            return "ElevenLabs API key not configured"
        }
        return nil
    }

    init(apiKey: String, language: AppLanguage) {
        self.apiKey = apiKey
        self.language = language
    }

    func startStreamingSession(
        keyterms: [String],
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) async throws -> BuddyStreamingTranscriptionSession {
        let session = ElevenLabsRealtimeASRSession(
            apiKey: apiKey,
            language: language,
            onTranscriptUpdate: onTranscriptUpdate,
            onFinalTranscriptReady: onFinalTranscriptReady,
            onError: onError
        )

        try await session.connect()
        return session
    }
}

// MARK: - Session Implementation

class ElevenLabsRealtimeASRSession: NSObject, BuddyStreamingTranscriptionSession {
    private let apiKey: String
    private let language: AppLanguage
    private let targetSampleRate: Int = 16000 // ElevenLabs requires 16kHz PCM

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var isConnected = false
    private var transcriptBuffer = ""

    // Audio converter for resampling
    private let audioConverter: BuddyPCM16AudioConverter

    private let onTranscriptUpdate: (String) -> Void
    private let onFinalTranscriptReady: (String) -> Void
    private let onError: (Error) -> Void

    var finalTranscriptFallbackDelaySeconds: TimeInterval {
        return 2.0 // ElevenLabs VAD is faster
    }

    init(
        apiKey: String,
        language: AppLanguage,
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) {
        self.apiKey = apiKey
        self.language = language
        self.audioConverter = BuddyPCM16AudioConverter(targetSampleRate: Double(self.targetSampleRate))
        self.onTranscriptUpdate = onTranscriptUpdate
        self.onFinalTranscriptReady = onFinalTranscriptReady
        self.onError = onError
        super.init()
    }

    func connect() async throws {
        print("🎤 ElevenLabs Scribe: Starting session with language=\(languageCode())")

        // Build WebSocket URL
        guard let url = URL(string: "wss://api.elevenlabs.io/v1/convai/conversation") else {
            throw ASRError.invalidURL
        }

        // Create URL session
        let config = URLSessionConfiguration.default
        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)

        // Create WebSocket request with API key
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")

        // Create WebSocket task
        webSocketTask = urlSession?.webSocketTask(with: request)
        webSocketTask?.resume()

        // Wait for connection
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5s

        isConnected = true
        print("✅ ElevenLabs Scribe: Connected")

        // Send configuration
        try await sendConfiguration()

        // Start receiving messages
        startReceiveLoop()
    }

    private func sendConfiguration() async throws {
        // Send initial configuration with language and VAD settings
        let config: [String: Any] = [
            "type": "conversation_initiation_client_data",
            "conversation_config_override": [
                "agent": [
                    "prompt": [
                        "prompt": "You are a transcription service. Only transcribe what the user says. Do not respond."
                    ],
                    "first_message": "",
                    "language": languageCode()
                ],
                "asr": [
                    "quality": "high",
                    "provider": "elevenlabs"
                ],
                "tts": [
                    "model_id": "eleven_turbo_v2_5",
                    "voice_id": "21m00Tcm4TlvDq8ikWAM"
                ]
            ]
        ]

        try await sendEvent(config)
        print("✅ ElevenLabs Scribe: Configuration sent")
    }

    private func languageCode() -> String {
        switch language {
        case .english:
            return "en"
        case .cantonese:
            return "zh" // ElevenLabs uses 'zh' for Chinese (both Mandarin and Cantonese)
        case .mandarin:
            return "zh"
        }
    }

    func appendAudioBuffer(_ audioBuffer: AVAudioPCMBuffer) {
        guard isConnected else { return }

        Task {
            do {
                // Convert to PCM16 mono at 16kHz
                guard let pcm16Data = audioConverter.convertToPCM16Data(from: audioBuffer) else {
                    print("⚠️ ElevenLabs Scribe: Failed to convert audio buffer")
                    return
                }

                print("🎤 ElevenLabs Scribe: Sending \(pcm16Data.count) bytes of audio")

                // Send as base64
                let base64Audio = pcm16Data.base64EncodedString()
                let event: [String: Any] = [
                    "type": "audio",
                    "audio": base64Audio
                ]

                try await sendEvent(event)
            } catch {
                print("❌ ElevenLabs Scribe: Error appending audio: \(error)")
                onError(error)
            }
        }
    }

    func requestFinalTranscript() {
        guard isConnected else { return }

        Task {
            do {
                print("🎤 ElevenLabs Scribe: Requesting final transcript")

                // ElevenLabs VAD handles this automatically, but we can signal end of turn
                let event: [String: Any] = [
                    "type": "user_transcript",
                    "user_transcript": transcriptBuffer
                ]

                try await sendEvent(event)

                // Return the buffered transcript
                if !transcriptBuffer.isEmpty {
                    onFinalTranscriptReady(transcriptBuffer)
                }
            } catch {
                onError(error)
            }
        }
    }

    func cancel() {
        Task {
            isConnected = false
            webSocketTask?.cancel(with: .goingAway, reason: nil)
            webSocketTask = nil
            urlSession?.invalidateAndCancel()
            urlSession = nil
            transcriptBuffer = ""
        }
    }

    // MARK: - WebSocket Communication

    private func sendEvent(_ event: [String: Any]) async throws {
        guard let webSocketTask = webSocketTask else {
            throw ASRError.notConnected
        }

        let jsonData = try JSONSerialization.data(withJSONObject: event)
        let message = URLSessionWebSocketTask.Message.string(String(data: jsonData, encoding: .utf8)!)

        try await webSocketTask.send(message)
    }

    private func startReceiveLoop() {
        Task {
            while isConnected {
                do {
                    guard let webSocketTask = webSocketTask else { break }

                    let message = try await webSocketTask.receive()

                    switch message {
                    case .string(let text):
                        if let data = text.data(using: .utf8),
                           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let type = json["type"] as? String {

                            await handleEvent(type: type, json: json)
                        }
                    case .data:
                        break
                    @unknown default:
                        break
                    }
                } catch {
                    if isConnected {
                        print("⚠️ ElevenLabs Scribe: Receive error: \(error)")
                    }
                    break
                }
            }
        }
    }

    private func handleEvent(type: String, json: [String: Any]) async {
        switch type {
        case "user_transcript":
            // Partial or committed transcript
            if let transcript = json["user_transcript"] as? String {
                transcriptBuffer = transcript
                onTranscriptUpdate(transcript)
                print("📝 ElevenLabs Scribe: Transcript: \(transcript)")
            }

        case "agent_response":
            // We don't want agent responses, only user transcripts
            break

        case "interruption":
            print("🔄 ElevenLabs Scribe: Interruption detected")

        case "ping":
            // Respond to ping
            Task {
                try? await sendEvent(["type": "pong"])
            }

        case "error":
            if let errorMsg = json["message"] as? String {
                print("❌ ElevenLabs Scribe: Error: \(errorMsg)")
                onError(ASRError.apiError(errorMsg))
            }

        default:
            break
        }
    }
}

// MARK: - URLSessionWebSocketDelegate

extension ElevenLabsRealtimeASRSession: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        print("✅ ElevenLabs Scribe: WebSocket connected")
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        print("🛑 ElevenLabs Scribe: WebSocket closed: \(closeCode)")
        isConnected = false
    }
}
