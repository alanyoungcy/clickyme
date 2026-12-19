//
//  APIYIRealtimeTTSClient.swift
//  leanring-buddy
//
//  APIYI Realtime WebSocket TTS client (supports both Realtime GA and BaiLian protocols)
//

import Foundation
import AVFoundation

class APIYIRealtimeTTSClient: BaseTTSClient {
    private let baseURL: String
    private let model: String
    private let apiKey: String
    private let protocolType: RealtimeProtocol
    private let voice: String
    private let language: AppLanguage

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var isConnected = false
    private var audioChunks: [Data] = []
    private var audioReceiveContinuation: CheckedContinuation<Data, Error>?

    init(baseURL: String, model: String, apiKey: String, protocol: RealtimeProtocol, voice: String, language: AppLanguage) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.protocolType = `protocol`
        self.voice = voice
        self.language = language
        super.init()
    }

    // MARK: - TTSClient Protocol

    override func synthesize(text: String) async throws -> Data {
        print("🔊 APIYIRealtimeTTS: Synthesizing text: \(text.prefix(50))...")

        // Connect if not already connected
        if !isConnected {
            try await connect()
        }

        // Reset audio chunks
        audioChunks = []

        // Send text input as conversation item
        let conversationItem: [String: Any] = [
            "type": "conversation.item.create",
            "item": [
                "type": "message",
                "role": "user",
                "content": [
                    ["type": "input_text", "text": text]
                ]
            ]
        ]

        try await sendEvent(conversationItem)

        // Request response
        try await sendEvent(["type": "response.create"])

        // Wait for all audio chunks to arrive
        let audioData = try await withCheckedThrowingContinuation { continuation in
            audioReceiveContinuation = continuation
        }

        print("✅ APIYIRealtimeTTS: Received \(audioData.count) bytes of audio")
        return audioData
    }

    override func stop() {
        super.stop()

        // Cancel current response if any
        if isConnected {
            Task {
                try? await sendEvent(["type": "response.cancel"])
            }
        }
    }

    // MARK: - WebSocket Management

    private func connect() async throws {
        print("🔌 APIYIRealtimeTTS: Connecting to WebSocket...")

        // Build WebSocket URL
        guard var urlComponents = URLComponents(string: baseURL) else {
            throw TTSError.connectionFailed
        }

        urlComponents.queryItems = [URLQueryItem(name: "model", value: model)]

        guard let url = urlComponents.url else {
            throw TTSError.connectionFailed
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

        // Send session.update with audio output configuration and language instruction
        var sessionUpdate = RealtimeProtocolHelper.buildSessionUpdate(
            protocol: protocolType,
            outputModalities: ["text", "audio"],  // APIYI requires both text and audio
            voice: voice,
            turnDetection: nil
        )

        // Add language-specific instruction
        let languageInstruction: String
        switch language {
        case .cantonese:
            languageInstruction = "Speak in Cantonese (廣東話). Use Cantonese pronunciation and vocabulary."
        case .mandarin:
            languageInstruction = "Speak in Mandarin Chinese (普通话). Use standard Mandarin pronunciation."
        case .english:
            languageInstruction = "Speak in English with clear pronunciation."
        }

        // Add instruction field based on protocol
        if protocolType == .realtimeGA {
            sessionUpdate["session"] = [
                "instructions": languageInstruction,
                "modalities": ["text", "audio"],
                "voice": voice
            ] as [String: Any]
        } else {
            // BaiLian protocol
            sessionUpdate["instruction"] = languageInstruction
        }

        print("🔊 APIYIRealtimeTTS: Language=\(language.rawValue), Voice=\(voice)")

        try await sendEvent(sessionUpdate)

        // Start receiving messages
        startReceiveLoop()

        isConnected = true
        print("✅ APIYIRealtimeTTS: Connected successfully")
    }

    private func disconnect() async {
        print("🛑 APIYIRealtimeTTS: Disconnecting")
        isConnected = false
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
    }

    private func sendEvent(_ event: [String: Any]) async throws {
        guard let webSocketTask = webSocketTask else {
            throw TTSError.connectionFailed
        }

        let jsonData = try JSONSerialization.data(withJSONObject: event)
        let message = URLSessionWebSocketTask.Message.string(String(data: jsonData, encoding: .utf8)!)

        try await webSocketTask.send(message)
    }

    private func waitForSessionCreated() async throws {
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
                            print("✅ APIYIRealtimeTTS: session.created received")
                            return
                        } else if type == "error" {
                            let errorMsg = json["error"] as? [String: Any]
                            let message = errorMsg?["message"] as? String ?? "Unknown error"
                            throw TTSError.synthesisAPIFailure(statusCode: 0, message: message)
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

        throw TTSError.connectionFailed
    }

    private func startReceiveLoop() {
        Task {
            while isConnected {
                do {
                    guard let message = try await webSocketTask?.receive() else {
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
                        print("⚠️ APIYIRealtimeTTS: Receive error: \(error)")
                    }
                    break
                }
            }
        }
    }

    @MainActor
    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            return
        }

        // Get event names based on protocol
        let audioDeltaEvent = RealtimeProtocolHelper.audioDeltaEventName(for: protocolType)

        switch type {
        case audioDeltaEvent:
            // Audio chunk received
            if let delta = json["delta"] as? String,
               let audioData = Data(base64Encoded: delta) {
                audioChunks.append(audioData)
            }

        case "response.done":
            // All audio received, combine chunks
            let combinedAudio = audioChunks.reduce(Data(), +)
            audioChunks = []

            // Convert PCM to WAV for playback
            let wavData = convertPCMToWAV(pcmData: combinedAudio, sampleRate: 24000)

            audioReceiveContinuation?.resume(returning: wavData)
            audioReceiveContinuation = nil

        case "error":
            if let error = json["error"] as? [String: Any],
               let message = error["message"] as? String {
                print("❌ APIYIRealtimeTTS: Error: \(message)")
                audioReceiveContinuation?.resume(throwing: TTSError.synthesisAPIFailure(statusCode: 0, message: message))
                audioReceiveContinuation = nil
            }

        default:
            break
        }
    }

    // MARK: - Audio Conversion

    private func convertPCMToWAV(pcmData: Data, sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1 // Mono
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate * Int(numChannels) * Int(bitsPerSample) / 8)
        let blockAlign = UInt16(numChannels * bitsPerSample / 8)
        let dataSize = UInt32(pcmData.count)

        var wavData = Data()

        // RIFF header
        wavData.append("RIFF".data(using: .ascii)!)
        wavData.append(contentsOf: withUnsafeBytes(of: (36 + dataSize).littleEndian) { Data($0) })
        wavData.append("WAVE".data(using: .ascii)!)

        // fmt chunk
        wavData.append("fmt ".data(using: .ascii)!)
        wavData.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Data($0) }) // Chunk size
        wavData.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Data($0) }) // Audio format (PCM)
        wavData.append(contentsOf: withUnsafeBytes(of: numChannels.littleEndian) { Data($0) })
        wavData.append(contentsOf: withUnsafeBytes(of: UInt32(sampleRate).littleEndian) { Data($0) })
        wavData.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian) { Data($0) })
        wavData.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian) { Data($0) })
        wavData.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian) { Data($0) })

        // data chunk
        wavData.append("data".data(using: .ascii)!)
        wavData.append(contentsOf: withUnsafeBytes(of: dataSize.littleEndian) { Data($0) })
        wavData.append(pcmData)

        return wavData
    }
}

// MARK: - URLSessionWebSocketDelegate

extension APIYIRealtimeTTSClient: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        print("✅ APIYIRealtimeTTS: WebSocket opened")
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        print("🛑 APIYIRealtimeTTS: WebSocket closed: \(closeCode)")
        isConnected = false
    }
}
