//
//  ElevenLabsScribeBatchProvider.swift
//  leanring-buddy
//
//  ElevenLabs Scribe v3 (batch/file-based speech-to-text)
//  Uses the documented REST API instead of undocumented WebSocket protocol
//

import Foundation
import AVFoundation

class ElevenLabsScribeBatchProvider: BuddyTranscriptionProvider {
    private let apiKey: String
    private let language: AppLanguage

    var displayName: String {
        return "ElevenLabs Scribe"
    }

    var requiresSpeechRecognitionPermission: Bool {
        return false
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
        let session = ElevenLabsScribeBatchSession(
            apiKey: apiKey,
            language: language,
            onTranscriptUpdate: onTranscriptUpdate,
            onFinalTranscriptReady: onFinalTranscriptReady,
            onError: onError
        )
        return session
    }
}

// MARK: - Session Implementation

class ElevenLabsScribeBatchSession: NSObject, BuddyStreamingTranscriptionSession {
    private let apiKey: String
    private let language: AppLanguage
    private let onTranscriptUpdate: (String) -> Void
    private let onFinalTranscriptReady: (String) -> Void
    private let onError: (Error) -> Void

    private var audioFile: AVAudioFile?
    private var audioFileURL: URL?
    private var isRecording = false

    var finalTranscriptFallbackDelaySeconds: TimeInterval {
        return 3.0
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
        self.onTranscriptUpdate = onTranscriptUpdate
        self.onFinalTranscriptReady = onFinalTranscriptReady
        self.onError = onError
        super.init()

        // Create temp file for recording
        let tempDir = FileManager.default.temporaryDirectory
        let fileName = "elevenlabs-recording-\(UUID().uuidString).m4a"
        self.audioFileURL = tempDir.appendingPathComponent(fileName)

        // Start recording immediately
        self.isRecording = true

        print("🎤 ElevenLabs Scribe: Ready to record to \(fileName)")
    }

    func appendAudioBuffer(_ audioBuffer: AVAudioPCMBuffer) {
        guard isRecording else { return }

        // Initialize audio file on first buffer
        if audioFile == nil {
            do {
                guard let url = audioFileURL else { return }

                // Create audio file settings for M4A
                let settings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: audioBuffer.format.sampleRate,
                    AVNumberOfChannelsKey: audioBuffer.format.channelCount,
                    AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                ]

                audioFile = try AVAudioFile(forWriting: url, settings: settings)
                print("🎤 ElevenLabs Scribe: Started recording")
            } catch {
                print("❌ ElevenLabs Scribe: Failed to create audio file: \(error)")
                onError(error)
                return
            }
        }

        // Write audio buffer to file
        do {
            try audioFile?.write(from: audioBuffer)
        } catch {
            print("❌ ElevenLabs Scribe: Failed to write audio: \(error)")
            onError(error)
        }
    }

    func requestFinalTranscript() {
        guard let url = audioFileURL else {
            print("❌ ElevenLabs Scribe: No audio file")
            return
        }

        isRecording = false
        audioFile = nil

        print("🎤 ElevenLabs Scribe: Finalizing and uploading...")

        Task {
            do {
                let transcript = try await transcribeFile(url)
                print("✅ ElevenLabs Scribe: Transcript: \(transcript.text)")
                onFinalTranscriptReady(transcript.text)
            } catch {
                print("❌ ElevenLabs Scribe: Transcription failed: \(error)")
                onError(error)
            }
        }
    }

    func cancel() {
        isRecording = false
        audioFile = nil

        // Clean up temp file
        if let url = audioFileURL {
            try? FileManager.default.removeItem(at: url)
        }

        print("🛑 ElevenLabs Scribe: Session canceled")
    }

    // MARK: - ElevenLabs API

    struct Transcript: Decodable {
        let text: String
        let language_code: String?
    }

    private func transcribeFile(_ fileURL: URL) async throws -> Transcript {
        let boundary = "Boundary-\(UUID().uuidString)"
        let apiURL = URL(string: "https://api.elevenlabs.io/v1/speech-to-text")!

        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()

        // Helper to add form field
        func addField(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }

        // Add form fields
        addField("model_id", "scribe_v3")
        addField("diarize", "false")

        // Add language if specified
        let langCode: String
        switch language {
        case .cantonese:
            langCode = "yue" // Cantonese (ISO 639-3)
        case .mandarin:
            langCode = "zh" // Mandarin Chinese (ISO 639-1)
        case .english:
            langCode = "en"
        }
        addField("language_code", langCode)

        // Add audio file
        let fileData = try Data(contentsOf: fileURL)
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileURL.lastPathComponent)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        print("🎤 ElevenLabs Scribe: Uploading \(fileData.count) bytes...")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw ElevenLabsScribeError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let errorMsg = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            print("❌ ElevenLabs Scribe: API error: \(errorMsg)")
            throw ElevenLabsScribeError.apiError(errorMsg)
        }

        // Debug: Log the raw API response
        if let responseString = String(data: data, encoding: .utf8) {
            print("🔍 ElevenLabs Scribe: API response: \(responseString)")
        }

        return try JSONDecoder().decode(Transcript.self, from: data)
    }

    deinit {
        cancel()
    }
}

// MARK: - Errors

enum ElevenLabsScribeError: LocalizedError {
    case invalidResponse
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from ElevenLabs"
        case .apiError(let message):
            return "ElevenLabs API error: \(message)"
        }
    }
}
