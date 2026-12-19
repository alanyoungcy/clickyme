//
//  APIYIRealtimeASRProvider.swift
//  leanring-buddy
//
//  APIYI Realtime WebSocket ASR provider (supports both Realtime GA and BaiLian protocols)
//

import Foundation
import AVFoundation

class APIYIRealtimeASRProvider: BuddyTranscriptionProvider {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let protocolType: RealtimeProtocol
    private let language: AppLanguage

    var displayName: String {
        return "APIYI Realtime (\(model))"
    }

    var requiresSpeechRecognitionPermission: Bool {
        return false // Network-based, doesn't need local speech permission
    }

    var isConfigured: Bool {
        return !apiKey.isEmpty
    }

    var unavailableExplanation: String? {
        if apiKey.isEmpty {
            return "APIYI API key not configured"
        }
        return nil
    }

    init(baseURL: String, model: String, apiKey: String, protocol: RealtimeProtocol, language: AppLanguage) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.protocolType = `protocol`
        self.language = language
    }

    // MARK: - BuddyTranscriptionProvider Protocol

    func startStreamingSession(
        keyterms: [String],
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) async throws -> any BuddyStreamingTranscriptionSession {
        let session = APIYIRealtimeASRSession(
            baseURL: baseURL,
            model: model,
            apiKey: apiKey,
            protocolType: protocolType,
            language: language,
            onTranscriptUpdate: onTranscriptUpdate,
            onFinalTranscriptReady: onFinalTranscriptReady,
            onError: onError
        )

        try await session.connect()
        return session
    }
}

// MARK: - Streaming Session

class APIYIRealtimeASRSession: NSObject, BuddyStreamingTranscriptionSession {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let protocolType: RealtimeProtocol
    private let language: AppLanguage
    private let targetSampleRate: Int

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var isConnected = false
    private var transcriptBuffer = ""
    private var isWaitingForFinalTranscript = false

    // Audio converter for resampling
    private let audioConverter: BuddyPCM16AudioConverter

    private let onTranscriptUpdate: (String) -> Void
    private let onFinalTranscriptReady: (String) -> Void
    private let onError: (Error) -> Void

    var finalTranscriptFallbackDelaySeconds: TimeInterval {
        return 3.0
    }

    init(
        baseURL: String,
        model: String,
        apiKey: String,
        protocolType: RealtimeProtocol,
        language: AppLanguage,
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.protocolType = protocolType
        self.language = language
        self.targetSampleRate = RealtimeProtocolHelper.inputSampleRate(for: protocolType)
        self.audioConverter = BuddyPCM16AudioConverter(targetSampleRate: Double(self.targetSampleRate))
        self.onTranscriptUpdate = onTranscriptUpdate
        self.onFinalTranscriptReady = onFinalTranscriptReady
        self.onError = onError
        super.init()
    }

    func connect() async throws {
        print("🎤 APIYIRealtimeASR: Starting session with model=\(model), protocol=\(protocolType)")

        // Build WebSocket URL
        guard var urlComponents = URLComponents(string: baseURL) else {
            throw ASRError.invalidURL
        }

        urlComponents.queryItems = [URLQueryItem(name: "model", value: model)]

        guard let url = urlComponents.url else {
            throw ASRError.invalidURL
        }

        // Create URL session
        let config = URLSessionConfiguration.default
        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)

        // Create WebSocket request
        var request = URLRequest(url: url)
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        // Create WebSocket task
        webSocketTask = urlSession?.webSocketTask(with: request)
        webSocketTask?.resume()

        // Wait for session.created
        try await waitForSessionCreated()

        // Send session.update to configure for text-only ASR with transcription-only instruction
        var sessionUpdate = RealtimeProtocolHelper.buildSessionUpdate(
            protocol: protocolType,
            outputModalities: ["text"],
            voice: nil,
            turnDetection: nil // Manual commit for push-to-talk
        )

        // Add system instruction to ensure transcription-only mode
        let transcriptionInstruction = "You are a speech transcription service. Your only task is to transcribe the audio input into text exactly as spoken. Do not respond, analyze, or comment on the content. Only output the verbatim transcription."

        // Add instructions field INSIDE the session object for both protocols
        if var session = sessionUpdate["session"] as? [String: Any] {
            session["instructions"] = transcriptionInstruction
            sessionUpdate["session"] = session
        }

        try await sendEvent(sessionUpdate)

        // Start receiving messages
        startReceiveLoop()

        isConnected = true
        print("✅ APIYIRealtimeASR: Session started successfully")
    }

    // MARK: - BuddyStreamingTranscriptionSession Protocol

    func appendAudioBuffer(_ audioBuffer: AVAudioPCMBuffer) {
        guard isConnected else { return }

        Task {
            do {
                // Convert to PCM16 mono at target sample rate
                guard let pcm16Data = audioConverter.convertToPCM16Data(from: audioBuffer) else {
                    print("⚠️ APIYIRealtimeASR: Failed to convert audio buffer")
                    return
                }

                print("🎤 APIYIRealtimeASR: Sending \(pcm16Data.count) bytes of audio")

                // Send as base64
                let base64Audio = pcm16Data.base64EncodedString()
                let event: [String: Any] = [
                    "type": "input_audio_buffer.append",
                    "audio": base64Audio
                ]

                try await sendEvent(event)
            } catch {
                print("❌ APIYIRealtimeASR: Error appending audio: \(error)")
                onError(error)
            }
        }
    }

    func requestFinalTranscript() {
        guard isConnected else { return }

        isWaitingForFinalTranscript = true

        Task {
            do {
                print("🎤 APIYIRealtimeASR: Finalizing transcript (commit)")

                // Commit the audio buffer
                try await sendEvent(["type": "input_audio_buffer.commit"])

                // Request response
                try await sendEvent(["type": "response.create"])
            } catch {
                isWaitingForFinalTranscript = false
                onError(error)
            }
        }
    }

    func cancel() {
        Task {
            // If we just requested final transcript, give it time to arrive
            if isWaitingForFinalTranscript {
                print("⏳ APIYIRealtimeASR: Waiting for final transcript before closing...")
                var attempts = 0
                let maxAttempts = 10 // 1 second total

                while isWaitingForFinalTranscript && attempts < maxAttempts {
                    try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
                    attempts += 1
                }

                if isWaitingForFinalTranscript {
                    print("⚠️ APIYIRealtimeASR: Timeout waiting for final transcript")
                }
            }

            isConnected = false
            isWaitingForFinalTranscript = false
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

    private func waitForSessionCreated() async throws {
        // Receive messages until we get session.created
        var attempts = 0
        let maxAttempts = 10

        while attempts < maxAttempts {
            if let message = try? await webSocketTask?.receive() {
                switch message {
                case .string(let text):
                    if let data = text.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let type = json["type"] as? String {

                        if type == "session.created" {
                            print("✅ APIYIRealtimeASR: session.created received")
                            return
                        } else if type == "error" {
                            let errorMsg = json["error"] as? [String: Any]
                            let message = errorMsg?["message"] as? String ?? "Unknown error"
                            throw ASRError.sessionError(message)
                        }
                    }
                case .data:
                    break
                @unknown default:
                    break
                }
            }

            attempts += 1
            try await Task.sleep(nanoseconds: 100_000_000) // 100ms
        }

        throw ASRError.sessionTimeout
    }

    private func startReceiveLoop() {
        Task {
            print("🔄 APIYIRealtimeASR: Starting receive loop")
            while isConnected {
                do {
                    guard let message = try await webSocketTask?.receive() else {
                        print("⚠️ APIYIRealtimeASR: Receive returned nil, stopping loop")
                        break
                    }

                    switch message {
                    case .string(let text):
                        handleMessage(text)
                    case .data:
                        break
                    @unknown default:
                        break
                    }
                } catch {
                    if isConnected {
                        print("⚠️ APIYIRealtimeASR: Receive error: \(error)")
                    }
                    break
                }
            }
            print("🛑 APIYIRealtimeASR: Receive loop ended (isConnected=\(isConnected))")
        }
    }

    @MainActor
    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            print("⚠️ APIYIRealtimeASR: Failed to parse message")
            return
        }

        print("📨 APIYIRealtimeASR: Received event: \(type)")

        // Get event names based on protocol
        let textDeltaEvent = RealtimeProtocolHelper.textDeltaEventName(for: protocolType)

        switch type {
        case textDeltaEvent:
            // Text delta for transcription
            if let delta = json["delta"] as? String {
                transcriptBuffer += delta
                onTranscriptUpdate(transcriptBuffer)
            }

        case "response.done":
            // Transcription complete
            print("✅ APIYIRealtimeASR: Transcript finalized: \(transcriptBuffer)")
            let finalTranscript = transcriptBuffer
            transcriptBuffer = ""
            isWaitingForFinalTranscript = false
            onFinalTranscriptReady(finalTranscript)

        case "error":
            if let error = json["error"] as? [String: Any],
               let message = error["message"] as? String {
                print("❌ APIYIRealtimeASR: Error: \(message)")
                onError(ASRError.apiError(message))
            }

        default:
            break
        }
    }
}

// MARK: - URLSessionWebSocketDelegate

extension APIYIRealtimeASRSession: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        print("✅ APIYIRealtimeASR: WebSocket connected")
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        print("🛑 APIYIRealtimeASR: WebSocket closed: \(closeCode)")
        isConnected = false
    }
}

// MARK: - Errors

enum ASRError: LocalizedError {
    case invalidURL
    case notConnected
    case sessionError(String)
    case sessionTimeout
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid WebSocket URL"
        case .notConnected:
            return "WebSocket not connected"
        case .sessionError(let message):
            return "Session error: \(message)"
        case .sessionTimeout:
            return "Session creation timeout"
        case .apiError(let message):
            return "API error: \(message)"
        }
    }
}
