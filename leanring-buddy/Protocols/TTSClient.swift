//
//  TTSClient.swift
//  leanring-buddy
//
//  Protocol abstraction for TTS clients (ElevenLabs, APIYI Realtime, OpenAI TTS, etc.)
//

import Foundation
import AVFoundation

/// Protocol for Text-to-Speech clients
protocol TTSClient {
    /// Synthesize text to audio and return audio data
    /// - Parameter text: The text to synthesize
    /// - Returns: Audio data (PCM or other format)
    func synthesize(text: String) async throws -> Data

    /// Play synthesized audio
    /// - Parameter audioData: The audio data to play
    func play(audioData: Data) async throws

    /// Stop current playback
    func stop()

    /// Whether audio is currently playing
    var isPlaying: Bool { get }
}

/// Base implementation with shared playback logic
class BaseTTSClient: NSObject, TTSClient {
    private var audioPlayer: AVAudioPlayer?
    private var playbackContinuation: CheckedContinuation<Void, Error>?

    var isPlaying: Bool {
        audioPlayer?.isPlaying ?? false
    }

    func synthesize(text: String) async throws -> Data {
        fatalError("Subclasses must implement synthesize(text:)")
    }

    func play(audioData: Data) async throws {
        return try await withCheckedThrowingContinuation { continuation in
            playbackContinuation = continuation

            do {
                audioPlayer = try AVAudioPlayer(data: audioData)
                audioPlayer?.delegate = self
                audioPlayer?.prepareToPlay()

                guard audioPlayer?.play() == true else {
                    throw TTSError.playbackFailed
                }
            } catch {
                continuation.resume(throwing: error)
                playbackContinuation = nil
            }
        }
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        playbackContinuation?.resume()
        playbackContinuation = nil
    }
}

extension BaseTTSClient: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        playbackContinuation?.resume()
        playbackContinuation = nil
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        if let error = error {
            playbackContinuation?.resume(throwing: error)
        } else {
            playbackContinuation?.resume(throwing: TTSError.decodeFailed)
        }
        playbackContinuation = nil
    }
}

enum TTSError: LocalizedError {
    case synthesisAPIFailure(statusCode: Int, message: String)
    case playbackFailed
    case decodeFailed
    case connectionFailed

    var errorDescription: String? {
        switch self {
        case .synthesisAPIFailure(let code, let message):
            return "TTS synthesis failed (HTTP \(code)): \(message)"
        case .playbackFailed:
            return "Audio playback failed to start"
        case .decodeFailed:
            return "Audio decode failed"
        case .connectionFailed:
            return "Failed to connect to TTS service"
        }
    }
}
