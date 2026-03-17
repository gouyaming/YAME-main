//
//  SpeechSynthesizer.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import AVFoundation
import SwiftUI

final class SpeechSynthesizer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, @unchecked
    Sendable
{
    static let shared = SpeechSynthesizer()

    var isEnabled: Bool {
        SettingsManager.shared.speechEnabled
    }

    @Published var isSpeaking: Bool = false
    // Add: Published property for spoken range
    @Published var spokenRange: NSRange? = nil

    // Track the full text being spoken incrementally
    @Published var fullText: String = ""
    @Published var lastSpokenIndex: Int = 0

    // Speech queue management
    @Published var isProcessingSpeechQueue: Bool = false

    // Cache for Siri voice to avoid repeated lookups
    private lazy var siriVoice: AVSpeechSynthesisVoice? = {
        return AVSpeechSynthesisVoice.siri
    }()

    // Structure to track speech segments with their position in full text
    private struct SpeechSegment {
        let text: String
        let startIndexInFullText: Int
    }

    private var speechQueue: [SpeechSegment] = []
    private var queueProcessingTask: Task<Void, Never>?

    private let synthesizer = AVSpeechSynthesizer()
    private override init() {
        super.init()
        synthesizer.delegate = self
        // Load current configuration during initialization
        currentConfig = Config()
    }

    struct Config {
        var rate: Float = AVSpeechUtteranceDefaultSpeechRate
        var volume: Float = 1.0
        var pitchMultiplier: Float = 1.0

        init() {
            // Read default settings from UserDefaults
            if let savedRate = UserDefaults.standard.object(forKey: "speechRate") as? Double {
                rate = Float(savedRate)
            }
        }
    }

    private var currentConfig = Config()
    private var speechFinishedContinuation: CheckedContinuation<Void, Never>?

    func speak(_ text: String, config: Config? = nil) {
        print("Speaking: \(text)")

        let cfg = config ?? currentConfig
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = cfg.rate
        utterance.volume = cfg.volume
        utterance.pitchMultiplier = cfg.pitchMultiplier
        utterance.voice = siriVoice
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    @MainActor
    func speakAndWait(_ text: String, config: Config? = nil) async {
        await withCheckedContinuation { continuation in
            self.speechFinishedContinuation = continuation
            self.speak(text, config: config)
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        // Reset incremental speech state
        fullText = ""
        lastSpokenIndex = 0
        // Cancel queue processing
        queueProcessingTask?.cancel()
        queueProcessingTask = nil
        Task { @MainActor in
            speechQueue.removeAll()
            isProcessingSpeechQueue = false
        }
    }

    // MARK: - Queue Management

    @MainActor
    func enqueueSpeech(_ text: String, startIndex: Int = 0) {
        let segment = SpeechSegment(text: text, startIndexInFullText: startIndex)
        speechQueue.append(segment)

        isProcessingSpeechQueue = true
        processQueueIfNeeded()
    }

    @MainActor
    private func processQueueIfNeeded() {
        guard queueProcessingTask == nil else { return }

        queueProcessingTask = Task {
            while !Task.isCancelled {
                let nextSegment: SpeechSegment?
                if speechQueue.isEmpty {
                    nextSegment = nil
                } else {
                    nextSegment = speechQueue.removeFirst()
                }

                guard let segment = nextSegment else {
                    break
                }
                await speakAndWait(segment.text)
            }

            await MainActor.run {
                isProcessingSpeechQueue = false
            }
            queueProcessingTask = nil
        }
    }

    @MainActor
    var isSpeakingOrProcessing: Bool {
        isSpeaking || isProcessingSpeechQueue
    }

    // MARK: - Incremental Speech

    @MainActor
    func startIncrementalSpeech() {
        // Stop any ongoing speech first
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        // Reset all tracking variables
        fullText = ""
        lastSpokenIndex = 0
        spokenRange = nil
        isSpeaking = false
        // Clear any existing queue when starting new incremental speech
        speechQueue.removeAll()
    }

    @MainActor
    func speakIncremental(_ newText: String) {
        // Update full text with new content
        fullText = newText

        // Find new text that hasn't been spoken yet
        let newTextStart = lastSpokenIndex
        let newTextEnd = fullText.count

        guard newTextEnd > newTextStart else { return }

        // Use dropFirst for better performance with long strings
        let newTextToSpeak = String(fullText.dropFirst(newTextStart))

        enqueueSpeech(newTextToSpeak, startIndex: newTextStart)
        lastSpokenIndex = newTextEnd
    }

    // Helper method to find natural sentence breakpoints
    private func findSentenceBreakpoints(in text: String) -> [Int] {
        let sentenceEndings: [Character] = [
            ".", "!", "?", "。", "！", "？", ",", ";", ":", "、", "，", "；", "：",
        ]
        let lineBreak: Character = "\n"

        var breakpoints: [Int] = []

        // Find all sentence ending positions
        for (i, char) in text.enumerated() {
            if sentenceEndings.contains(char) || char == lineBreak {
                breakpoints.append(i)
            }
        }

        return breakpoints
    }

    func updateConfig(_ config: Config) {
        currentConfig = config
    }

    // MARK: - AVSpeechSynthesizerDelegate Optional Implementation
    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
    ) {
        // Extendable: Speech completion callback
        speechFinishedContinuation?.resume()
        speechFinishedContinuation = nil
        isSpeaking = false
    }
    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance
    ) {
        // Extendable: Speech cancellation callback
        speechFinishedContinuation?.resume()
        speechFinishedContinuation = nil
        isSpeaking = false
        // Reset spoken range when cancelled
        spokenRange = nil
    }
    // Add: Track spoken range for real-time subtitle highlight
    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        if SettingsManager.shared.speechMode == .synchronous {
            if let existingRange = self.spokenRange {
                let text = utterance.speechString as NSString
                let speakingText = text.substring(with: characterRange)
                let rangeInFullText = (fullText as NSString).range(of: speakingText)
                
                // Check if range was found and is valid (not smaller than existing range)
                if rangeInFullText.location != NSNotFound {
                    let newLength = rangeInFullText.location + rangeInFullText.length
                    if newLength > existingRange.length {
                        self.spokenRange = NSRange(
                            location: 0,
                            length: newLength
                        )
                    } else {
                        // Fallback: append to existing range
                        self.spokenRange = NSRange(
                            location: 0,
                            length: existingRange.length + characterRange.length
                        )
                    }
                } else {
                    // Fallback: append to existing range when not found
                    self.spokenRange = NSRange(
                        location: 0,
                        length: existingRange.length + characterRange.length
                    )
                }
            } else {
                self.spokenRange = characterRange
            }
        } else {
            self.spokenRange = characterRange
        }
    }
}

extension AVSpeechSynthesisVoice {

    static var siri: AVSpeechSynthesisVoice? {
        let availableVoices = AVSpeechSynthesisVoice.speechVoices()
        let currentLocaleID = Locale.current.identifier.replacingOccurrences(of: "_", with: "-")
            .lowercased()

        if let exactMatch = availableVoices.first(where: {
            $0.language.lowercased() == currentLocaleID
                && $0.identifier.lowercased().contains("com.apple.ttsbundle.siri")
        }) {
            return exactMatch
        }

        if let languageCode = Locale.current.language.languageCode?.identifier.lowercased() {
            if let partialMatch = availableVoices.first(where: {
                $0.language.lowercased().hasPrefix(languageCode)
                    && $0.identifier.lowercased().contains("com.apple.ttsbundle.siri")
            }) {
                return partialMatch
            }
        }

        return AVSpeechSynthesisVoice(language: currentLocaleID)
    }
}
