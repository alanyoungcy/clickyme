//
//  ElevenLabsTTSClient.swift
//  leanring-buddy
//
//  ElevenLabs TTS client using direct API (not Cloudflare Worker proxy)
//  Based on capco-threatdefend implementation with multi-language support
//

import AVFoundation
import Foundation

@MainActor
final class ElevenLabsTTSClient: BaseTTSClient {
    private let apiKey: String
    private let voiceId: String
    private let model: String
    private let session: URLSession

    init(apiKey: String = "", voiceId: String = "21m00Tcm4TlvDq8ikWAM", model: String = "eleven_turbo_v2_5") {
        self.apiKey = apiKey
        self.voiceId = voiceId
        self.model = model

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 300
        self.session = URLSession(configuration: configuration)

        super.init()
    }

    // MARK: - TTSClient Protocol

    override func synthesize(text: String) async throws -> Data {
        guard !apiKey.isEmpty else {
            print("❌ ElevenLabs: API key not configured")
            throw TTSError.connectionFailed
        }

        print("🔊 ElevenLabs: Synthesizing audio for text: \(text.prefix(50))...")
        print("🔊 ElevenLabs: Using voice=\(voiceId), model=\(model)")

        // Build request URL
        let urlString = "https://api.elevenlabs.io/v1/text-to-speech/\(voiceId)"
        guard let url = URL(string: urlString) else {
            throw TTSError.connectionFailed
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Build request body - voice settings from capco implementation
        let body: [String: Any] = [
            "text": text,
            "model_id": model,
            "voice_settings": [
                "stability": 0.35,
                "similarity_boost": 0.75,
                "style": 0.0,
                "use_speaker_boost": true
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            print("❌ ElevenLabs: Invalid response")
            throw TTSError.connectionFailed
        }

        print("🔊 ElevenLabs: Response status: \(httpResponse.statusCode)")

        guard (200...299).contains(httpResponse.statusCode) else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            print("❌ ElevenLabs: API error (\(httpResponse.statusCode)): \(errorBody)")
            throw TTSError.synthesisAPIFailure(statusCode: httpResponse.statusCode, message: errorBody)
        }

        try Task.checkCancellation()

        print("🔊 ElevenLabs TTS: synthesized \(data.count / 1024)KB audio")
        return data
    }

    // MARK: - Legacy Method (for compatibility)

    /// Legacy method that combines synthesis and playback.
    /// Throws on network or decoding errors. Cancellation-safe.
    func speakText(_ text: String) async throws {
        let audioData = try await synthesize(text: text)
        try await play(audioData: audioData)
    }
}
