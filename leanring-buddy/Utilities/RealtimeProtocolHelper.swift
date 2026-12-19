//
//  RealtimeProtocolHelper.swift
//  leanring-buddy
//
//  Helper for APIYI Realtime WebSocket protocol handling (Realtime GA vs BaiLian)
//

import Foundation

struct RealtimeProtocolHelper {

    // MARK: - Session Update

    /// Build session.update event based on protocol family
    static func buildSessionUpdate(
        protocol: RealtimeProtocol,
        outputModalities: [String],
        voice: String? = nil,
        turnDetection: TurnDetection? = nil
    ) -> [String: Any] {

        switch `protocol` {
        case .realtimeGA:
            return buildRealtimeGASessionUpdate(
                outputModalities: outputModalities,
                voice: voice,
                turnDetection: turnDetection
            )

        case .baiLian:
            return buildBaiLianSessionUpdate(
                outputModalities: outputModalities,
                voice: voice,
                turnDetection: turnDetection
            )
        }
    }

    private static func buildRealtimeGASessionUpdate(
        outputModalities: [String],
        voice: String?,
        turnDetection: TurnDetection?
    ) -> [String: Any] {
        var audioInput: [String: Any] = [
            "format": ["type": "audio/pcm", "rate": 24000]
        ]

        if let td = turnDetection {
            audioInput["turn_detection"] = td.toDict()
        } else {
            audioInput["turn_detection"] = NSNull()
        }

        audioInput["transcription"] = ["model": "whisper-1"]

        var audioOutput: [String: Any] = [
            "format": ["type": "audio/pcm", "rate": 24000]
        ]

        if let voice = voice {
            audioOutput["voice"] = voice
        }

        return [
            "type": "session.update",
            "session": [
                "type": "realtime",
                "output_modalities": outputModalities,
                "audio": [
                    "input": audioInput,
                    "output": audioOutput
                ]
            ]
        ]
    }

    private static func buildBaiLianSessionUpdate(
        outputModalities: [String],
        voice: String?,
        turnDetection: TurnDetection?
    ) -> [String: Any] {
        var session: [String: Any] = [
            "modalities": outputModalities,
            "input_audio_format": "pcm",
            "output_audio_format": "pcm",
            "input_audio_transcription": ["model": "qwen3-asr-flash-realtime"]
        ]

        if let voice = voice {
            session["voice"] = voice
        }

        if let td = turnDetection {
            session["turn_detection"] = td.toDict()
        } else {
            session["turn_detection"] = NSNull()
        }

        return [
            "type": "session.update",
            "session": session
        ]
    }

    // MARK: - Event Names

    /// Get the text delta event name for the protocol
    static func textDeltaEventName(for protocol: RealtimeProtocol) -> String {
        switch `protocol` {
        case .realtimeGA:
            return "response.output_text.delta"
        case .baiLian:
            return "response.text.delta"
        }
    }

    /// Get the audio delta event name for the protocol
    static func audioDeltaEventName(for protocol: RealtimeProtocol) -> String {
        switch `protocol` {
        case .realtimeGA:
            return "response.output_audio.delta"
        case .baiLian:
            return "response.audio.delta"
        }
    }

    /// Get the audio transcript delta event name for the protocol
    static func audioTranscriptDeltaEventName(for protocol: RealtimeProtocol) -> String {
        switch `protocol` {
        case .realtimeGA:
            return "response.output_audio_transcript.delta"
        case .baiLian:
            return "response.audio_transcript.delta"
        }
    }

    // MARK: - Sample Rates

    /// Get required input sample rate for protocol
    static func inputSampleRate(for protocol: RealtimeProtocol) -> Int {
        switch `protocol` {
        case .realtimeGA:
            return 24000
        case .baiLian:
            return 16000
        }
    }

    /// Get output sample rate (always 24000 for both protocols)
    static func outputSampleRate(for protocol: RealtimeProtocol) -> Int {
        return 24000
    }
}

// MARK: - Turn Detection

struct TurnDetection {
    enum DetectionType: String {
        case serverVAD = "server_vad"
        case semanticVAD = "semantic_vad"
    }

    let type: DetectionType
    let threshold: Double?
    let prefixPaddingMs: Int?
    let silenceDurationMs: Int?

    init(type: DetectionType, threshold: Double? = nil, prefixPaddingMs: Int? = nil, silenceDurationMs: Int? = nil) {
        self.type = type
        self.threshold = threshold
        self.prefixPaddingMs = prefixPaddingMs
        self.silenceDurationMs = silenceDurationMs
    }

    func toDict() -> [String: Any] {
        var dict: [String: Any] = ["type": type.rawValue]

        if let threshold = threshold {
            dict["threshold"] = threshold
        }
        if let prefixPaddingMs = prefixPaddingMs {
            dict["prefix_padding_ms"] = prefixPaddingMs
        }
        if let silenceDurationMs = silenceDurationMs {
            dict["silence_duration_ms"] = silenceDurationMs
        }

        return dict
    }
}
