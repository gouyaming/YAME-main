//
//  SettingsView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import AVFoundation
import AcknowList
import SwiftUI
import enum Video.CameraPreset
import class Video.CameraController

struct SettingsView: View {
    @Bindable var model: FastVLMModel
    @ObservedObject private var settingsManager = SettingsManager.shared
    @State var cameraController: CameraController

    private let minRate: Double = 0.1
    private let maxRate: Double = 1.0
    private let defaultRate: Double = .init(AVSpeechUtteranceDefaultSpeechRate)

    @Environment(\.dismiss) private var dismiss

    @State var isShowingCapabilityTest = false
    @State private var supportedPresets: [CameraPreset] = []

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Speech & Audio")) {
                    Toggle(isOn: $settingsManager.speechEnabled) {
                        HStack {
                            Image(systemName: "speaker.wave.2.fill")
                            Text("Speech Enabled")
                                #if os(macOS)
                                    .font(.body)
                                #endif
                        }
                    }
                    .accessibilityLabel("Speech enabled")
                    .accessibilityHint("Double tap to toggle speech output.")
                    .onChange(of: settingsManager.speechEnabled) { _, newValue in
                        if !newValue && SpeechSynthesizer.shared.isSpeaking {
                            SpeechSynthesizer.shared.stop()
                        }
                    }

                    if settingsManager.speechEnabled {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "speedometer")
                                Text("Speech Rate")
                                    #if os(macOS)
                                        .font(.body)
                                    #endif
                                Spacer()
                                Text(speechRateDescription)
                                    .foregroundStyle(.secondary)
                                    #if os(macOS)
                                        .font(.callout)
                                    #endif
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Speech rate")
                            .accessibilityValue(speechRateDescription)

                            HStack {
                                #if os(macOS)
                                    Spacer()
                                    Slider(
                                        value: $settingsManager.speechRate,
                                        in: minRate...maxRate
                                    ) {
                                        Text("Speech Rate")
                                    } minimumValueLabel: {
                                        Image(systemName: "tortoise")
                                    } maximumValueLabel: {
                                        Image(systemName: "hare")
                                    }
                                    .accessibilityLabel("Adjust speech rate")
                                    .accessibilityValue(speechRateDescription)
                                    .onChange(of: settingsManager.speechRate) { _, _ in
                                        updateSpeechConfig()
                                    }
                                    .frame(width: 280)
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                                #else
                                    Slider(
                                        value: $settingsManager.speechRate,
                                        in: minRate...maxRate
                                    ) {
                                        Text("Speech Rate")
                                    } minimumValueLabel: {
                                        Image(systemName: "tortoise")
                                    } maximumValueLabel: {
                                        Image(systemName: "hare")
                                    }
                                    .accessibilityLabel("Adjust speech rate")
                                    .accessibilityValue(speechRateDescription)
                                    .onChange(of: settingsManager.speechRate) { _, _ in
                                        updateSpeechConfig()
                                    }
                                #endif
                            }
                            HStack {
                                Spacer()
                                Button {
                                    settingsManager.speechRate = defaultRate
                                    updateSpeechConfig()
                                } label: {
                                    Text("Restore")
                                        .font(.caption)
                                }
                                .accessibilityLabel("Restore default speech rate")
                                .accessibilityHint(
                                    "Double tap to reset speech rate to default."
                                )
                                #if os(macOS)
                                    .buttonStyle(.bordered)
                                #endif
                            }
                        }
                        #if os(macOS)
                            .padding(.vertical, 4)
                        #endif

                        // Speech Mode Selection
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "clock.fill")
                                Text("Speech Mode")
                                    #if os(macOS)
                                        .font(.body)
                                    #endif
                                Spacer()
                            }

                            Picker("Speech Mode", selection: $settingsManager.speechMode) {
                                ForEach(SpeechMode.allCases, id: \.self) { mode in
                                    Text(mode.description).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Speech mode")
                            .accessibilityHint(
                                "Choose between real-time speech and speech after completion")

                            // Add explanation text for the speech modes
                            Text(speechModeExplanation)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.top, 2)
                        }
                        #if os(macOS)
                            .padding(.vertical, 4)
                        #endif
                    }

                    Toggle(isOn: $settingsManager.subtitleEnabled) {
                        HStack {
                            Image(systemName: "captions.bubble.fill")
                            Text("Subtitle")
                                #if os(macOS)
                                    .font(.body)
                                #endif
                        }
                    }
                    .accessibilityLabel("Subtitle enabled")
                    .accessibilityHint("Double tap to toggle subtitle display.")
                }
                
                Section(header: Text("Video & Detection")) {
                    Toggle(isOn: $settingsManager.isFrameSimilarityDetectionEnabled) {
                        HStack {
                            Image(systemName: "eye.fill")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Frame Similarity Detection")
                                Text("Skip similar frames to reduce model inference")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .accessibilityLabel("Frame similarity detection")
                    .accessibilityHint("Double tap to toggle frame similarity detection to skip similar frames.")
                    
                    if settingsManager.isFrameSimilarityDetectionEnabled {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "square.3.layers.3d.bottom.filled")
                                Text("Similarity Threshold")
                                Spacer()
                                Text(String(format: "%.2f", settingsManager.similarityThreshold))
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Similarity threshold")
                            .accessibilityValue(String(format: "%.2f", settingsManager.similarityThreshold))

                            HStack {
                                Slider(
                                    value: $settingsManager.similarityThreshold,
                                    in: 0.1...0.99,
                                    step: 0.01
                                ) {
                                    Text("Similarity Threshold")
                                } minimumValueLabel: {
                                    Text("0.1")
                                        .font(.caption)
                                } maximumValueLabel: {
                                    Text("0.99")
                                        .font(.caption)
                                }
                                .accessibilityLabel("Adjust similarity threshold")
                                .accessibilityValue(String(format: "%.2f", settingsManager.similarityThreshold))
                            }
                            
                            Text("Higher values detect smaller changes between frames")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                    
                    // Camera Preset Setting
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "video.fill")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Video Quality")
                                Text("Higher quality increases processing load")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        
                        Picker("Camera Preset", selection: $settingsManager.cameraPreset) {
                            ForEach(supportedPresets) { preset in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.description)
                                    Text(preset.performanceLevel)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .tag(preset)
                            }
                        }
                        #if os(iOS)
                        .pickerStyle(.navigationLink)
                        #endif
                        .accessibilityLabel("Video quality preset")
                        .accessibilityHint("Choose video quality preset for camera")
                        .onAppear {
                            updateSupportedPresets()
                        }
                        
                        if supportedPresets.count < CameraPreset.allCases.count {
                            Text("Some quality settings unavailable for current camera")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .padding(.top, 4)
                        }
                    }
                    .padding(.vertical, 4)
                    
                    // OCR Setting
                    Toggle(isOn: $settingsManager.ocrEnabled) {
                        HStack {
                            Image(systemName: "text.viewfinder")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("OCR Text Recognition")
                                Text("Detect and include text from images in analysis")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .accessibilityLabel("OCR text recognition")
                    .accessibilityHint("Double tap to toggle optical character recognition to detect text in images.")
                    
                    if settingsManager.ocrEnabled {
                        Toggle(isOn: $settingsManager.ocrDirectOutput) {
                            HStack {
                                Image(systemName: "arrow.right.circle")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("OCR Direct Output")
                                    Text("Return OCR results directly without model processing")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .accessibilityLabel("OCR direct output")
                        .accessibilityHint("Double tap to toggle OCR direct output mode.")
                    }
                }

                #if os(iOS)
                Section(header: Text("Device")) {
                    Button {
                        isShowingCapabilityTest = true
                    } label: {
                        HStack {
                            Image(systemName: "cpu.fill")
                            Text("Device Capability Test")
                                #if os(macOS)
                                    .font(.body)
                                #endif
                        }
                    }
                    .foregroundColor(.primary)
                    .accessibilityLabel("Device Capability Test")
                    .accessibilityHint("Double tap to test device capabilities.")
                }
                #endif

                Section(header: Text("Model Settings")) {
                    NavigationLink {
                        ModelSelectionView(model: model)
                    } label: {
                        HStack {
                            Image(systemName: "brain.head.profile.fill")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Model Selection")
                                Text("Current: \(settingsManager.selectedModelType.size)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .accessibilityLabel("Model Selection")
                    .accessibilityHint("Double tap to select model type.")
                    
                    NavigationLink {
                        ModelParametersView(model: model)
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Model Parameters")
                                Text("Temperature: \(String(format: "%.1f", settingsManager.temperature)), Max Tokens: \(settingsManager.maxTokens)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .accessibilityLabel("Model Parameters")
                    .accessibilityHint("Double tap to adjust model generation parameters.")
                }

                Section(header: Text("About")) {
                    /// AcknowList
                    NavigationLink {
                        if let list = AcknowParser.defaultAcknowList() {
                            let acknowledgements = list.acknowledgements + [.fastVLM]
                            AcknowListSwiftUIView(acknowledgements: acknowledgements)
                        }
                    } label: {
                        HStack {
                            Image(systemName: "heart.fill")
                            Text("Acknowledgements")
                        }
                    }
                    .accessibilityLabel("Acknowledgements")
                    .accessibilityHint("Double tap to view open source acknowledgements.")
                    /// Feedback
                    Button {
                        if let url = URL(
                            string: "mailto:lhuany@gmail.com?subject=Feedback for YAME")
                        {
                            #if os(iOS)
                                UIApplication.shared.open(url)
                            #elseif os(macOS)
                                NSWorkspace.shared.open(url)
                            #endif
                        }
                    } label: {
                        HStack {
                            Image(systemName: "envelope.fill")
                            Text("Feedback")
                        }
                    }
                    .foregroundColor(.primary)
                    .accessibilityLabel("Feedback")
                    .accessibilityHint("Double tap to send feedback via email.")
                    /// AppStore Rating
                    Button {
                        if let url = URL(
                            string:
                                "https://apps.apple.com/app/id6745918382?action=write-review")
                        {
                            #if os(iOS)
                                UIApplication.shared.open(url)
                            #elseif os(macOS)
                                NSWorkspace.shared.open(url)
                            #endif
                        }
                    } label: {
                        HStack {
                            Image(systemName: "star.fill")
                            Text("Rate on AppStore")
                        }
                    }
                    .foregroundColor(.primary)
                    .accessibilityLabel("Rate on AppStore")
                    .accessibilityHint("Double tap to rate this app on the App Store.")
                    HStack {
                        Image(systemName: "app.fill")
                        Text("YAME")
                            .font(.headline)
                        Spacer()
                        Text(appVersionAndBuild)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("App version")
                    .accessibilityValue(appVersionAndBuild)
                }
            }
            #if os(iOS)
                .sheet(isPresented: $isShowingCapabilityTest) {
                    DeviceCapabilityView(details: DeviceCapability.testAndFetchDetails())
                }
            #endif
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            #if os(macOS)
                .formStyle(.grouped)
                .padding(.top, 20)
            #endif
        }
    }

    private var appVersionAndBuild: String {
        let version =
            Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
        return "\(version) (\(build))"
    }

    private var speechRateDescription: LocalizedStringKey {
        if settingsManager.speechRate < defaultRate - 0.2 {
            return "Very Slow"
        } else if settingsManager.speechRate < defaultRate - 0.1 {
            return "Slow"
        } else if settingsManager.speechRate > defaultRate + 0.2 {
            return "Very Fast"
        } else if settingsManager.speechRate > defaultRate + 0.1 {
            return "Fast"
        } else {
            return "Normal"
        }
    }

    private var speechModeExplanation: LocalizedStringKey {
        switch settingsManager.speechMode {
        case .synchronous:
            return "Reads text incrementally as it's generated"
        case .asynchronous:
            return "Reads the complete text after generation finishes"
        }
    }

    // 更新语音配置
    private func updateSpeechConfig() {
        var config = SpeechSynthesizer.Config()
        config.rate = Float(settingsManager.speechRate)
        SpeechSynthesizer.shared.updateConfig(config)
    }
    
    private func updateSupportedPresets() {
        supportedPresets = cameraController.getSupportedPresets()
        
        // Check if current preset is supported, if not, downgrade
        if !supportedPresets.contains(settingsManager.cameraPreset) {
            let fallbackPreset = cameraController.getBestFallbackPreset(from: supportedPresets)
            settingsManager.cameraPreset = fallbackPreset
        }
    }
}

extension String: @retroactive Identifiable {
    public var id: String { self }
}

#Preview {
    SettingsView(model: FastVLMModel(), cameraController: CameraController())
}
