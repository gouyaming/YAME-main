//
//  SettingsManager.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import AVFoundation
import enum Video.CameraPreset
import SwiftUI

enum SpeechMode: String, CaseIterable, Codable {
    case synchronous = "synchronous"  // Real-time speech while generating text
    case asynchronous = "asynchronous"  // Speak after text generation completes

    var description: LocalizedStringKey {
        switch self {
        case .synchronous:
            return "Real-time Speech"
        case .asynchronous:
            return "After Completion"
        }
    }
}

class SettingsManager: ObservableObject {

    @AppStorage("speechEnabled") var speechEnabled = true
    @AppStorage("speechRate") var speechRate: Double = Double(
        AVSpeechUtteranceDefaultSpeechRate)
    @AppStorage("speechMode") var speechMode: SpeechMode = .synchronous

    @AppStorage("subtitleEnabled") var subtitleEnabled = true

    @AppStorage("selectedModelType") var selectedModelType: FastVLMModelType = .small
    
    // Model generation parameters
    @AppStorage("temperature") var temperature: Double = 0.2
    @AppStorage("topP") var topP: Double = 0.9
    @AppStorage("repetitionPenalty") var repetitionPenalty: Double = 1.2
    @AppStorage("maxTokens") var maxTokens: Int = 120
    
    // Frame similarity detection
    @AppStorage("isFrameSimilarityDetectionEnabled") var isFrameSimilarityDetectionEnabled: Bool = true
    @AppStorage("similarityThreshold") var similarityThreshold: Double = 0.9
    
    // Camera settings
    @AppStorage("cameraPreset") var cameraPreset: CameraPreset = .hd720p
    
    // OCR settings
    @AppStorage("ocrEnabled") var ocrEnabled: Bool = false
    @AppStorage("ocrDirectOutput") var ocrDirectOutput: Bool = false

    static let shared = SettingsManager()

}
