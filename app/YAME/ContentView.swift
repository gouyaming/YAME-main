//
//  ContentView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import AVFoundation
import MLXLMCommon
import SwiftUI
import Video

// support swift 6
extension CVImageBuffer: @unchecked @retroactive Sendable {}
extension CMSampleBuffer: @unchecked @retroactive Sendable {}

// delay between frames -- controls the frame rate of the updates
let FRAME_DELAY = Duration.milliseconds(1)

struct ContentView: View {
    @State private var camera = CameraController()
    @State private var model = FastVLMModel(
        configuration: SettingsManager.shared.selectedModelType.configuration)

    /// stream of frames -> VideoFrameView, see distributeVideoFrames
    @State private var framesToDisplay: AsyncStream<CVImageBuffer>?

    @State private var selectedTask: VisionTask = .describeImage

    @State private var isShowingSettings: Bool = false

    @State private var isTorchEnabled: Bool = false

    @State private var selectedCameraType: CameraType = .continuous

    @State private var taskState: VisionTaskState = .loading

    @ObservedObject var settingsManager = SettingsManager.shared

    @ObservedObject var speechSynthesizer = SpeechSynthesizer.shared
    
    @ObservedObject var ocrProcessor = OCRProcessor.shared

    @State private var isShowingDeviceCapabilities: Bool = false

    // Animation state for main view
    @State private var hasAppeared: Bool = false
    // Animation state for video blur
    @State private var videoAppeared: Bool = false

    #if os(iOS)
        @State private var deviceCapabilityDetails: DeviceCapabilityDetails?
    #endif

    private var toolbarItemPlacement: ToolbarItemPlacement {
        var placement: ToolbarItemPlacement = .navigation
        #if os(iOS)
            placement = .topBarLeading
        #endif
        return placement
    }

    private func updateTaskState() {
        if !camera.isRunning {
            taskState = .paused
        } else {
            switch model.loadState {
            case .idle:
                taskState = .loading
            case .loading:
                taskState = .loading
            case .loaded:
                if ocrProcessor.isProcessing {
                    taskState = .ocr
                } else {
                    switch model.evaluationState {
                    case .idle:
                        taskState =
                            (speechSynthesizer.isSpeaking || speechSynthesizer.isProcessingSpeechQueue)
                                ? .speaking : .idle
                    case .generatingResponse:
                        taskState = .thinking
                    case .processingPrompt:
                        taskState = .seeing
                    }
                }
            case .failed:
                taskState = .loadFailed
            }
        }
    }

    #if os(iOS)
        var videoAspectRatio: CGFloat {
            /// ipad
            if UIDevice.current.userInterfaceIdiom == .pad {
                return 1
            }

            return 3 / 4
        }
    #endif

    var body: some View {
        NavigationStack {
            VStack {
                if let framesToDisplay {
                    VideoFrameView(
                        frames: framesToDisplay,
                        cameraType: selectedCameraType,
                        isBackCamera: camera.backCamera,
                        currentPreset: settingsManager.cameraPreset,
                        action: { frame in
                            processSingleFrame(frame)
                        }
                    )
                    #if os(iOS)
                    .aspectRatio(videoAspectRatio, contentMode: .fit)
                    #else
                    .aspectRatio(16 / 9, contentMode: .fit)
                    #endif
                    .accessibilityLabel("Video preview")
                    .accessibilityHint("Double tap to analyze the current frame.")
                    #if DEBUG
                        .overlay(alignment: .topLeading) {
                            if !model.promptTime.isEmpty {
                                Text("TTFT \(model.promptTime)")
                                    .font(.caption)
                                    .foregroundStyle(.white)
                                    .monospaced()
                                    .padding(.vertical, 4.0)
                                    .padding(.horizontal, 6.0)
                                    .background(alignment: .center) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.black.opacity(0.6))
                                    }
                                    .padding([.top, .leading], 8)
                                    .accessibilityHidden(true)
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            Text("SIM \(camera.actualSimilarity)")
                                .font(.caption)
                                .foregroundStyle(.white)
                                .monospaced()
                                .padding(.vertical, 4.0)
                                .padding(.horizontal, 6.0)
                                .background(alignment: .center) {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(camera.actualSimilarity < camera.similarityThreshold ? Color.red : Color.black.opacity(0.6))
                                }
                                .padding([.top, .trailing], 8)
                                .accessibilityHidden(true)
                        }
                    #endif
                        .overlay(alignment: .top) {
                            if camera.permissionGranted {
                                StateView(taskState: taskState)
                                #if os(iOS)
                                    .offset(y: -40)
                                #elseif os(macOS)
                                    .padding(.top, 8)
                                #endif
                                    .accessibilityElement()
                                    .accessibilityLabel("Status")
                                    .accessibilityValue(taskState.rawValue.capitalized.localized())
                                    .opacity(hasAppeared ? 1 : 0)
                                    .animation(.easeInOut(duration: 0.6), value: hasAppeared)
                            }
                        }
                        .overlay(alignment: .bottom) {
                            if settingsManager.subtitleEnabled {
                                SubtitleView(
                                    text: $model.output, spokenRange: $speechSynthesizer.spokenRange
                                )
                            }
                        }
                        .overlay(alignment: .center) {
                            if camera.authorizationStatus == .denied {
                                CameraAccessDeniedView()
                                    .opacity(hasAppeared ? 1 : 0)
                                    .animation(.easeInOut(duration: 0.6).delay(0.3), value: hasAppeared)
                            }
                        }
                        // Video blur transition
                        .blur(radius: videoAppeared ? 0 : 16)
                        .animation(.easeOut(duration: 1.0), value: videoAppeared)
                        .onAppear {
                            videoAppeared = true
                            hasAppeared = true
                        }
                    #if os(macOS)
                        .frame(maxWidth: .infinity)
                    #endif
                }

                #if os(iOS)
                    if UIDevice.current.userInterfaceIdiom == .pad {
                        Spacer()
                    }
                #endif

                BottomControls(
                    isSpeaking: $speechSynthesizer.isSpeaking,
                    settingsManager: settingsManager,
                    cameraIsRunning: $camera.isRunning,
                    isTorchEnabled: $isTorchEnabled,
                    selectedCameraType: $selectedCameraType,
                    permissionGranted: camera.permissionGranted,
                    onSpeechToggle: {
                        if settingsManager.speechEnabled {
                            SpeechSynthesizer.shared.stop()
                        } else {
                            settingsManager.speechEnabled = true
                        }
                        hapticFeedback()
                    },
                    onCameraToggle: {
                        withAnimation {
                            if camera.isRunning {
                                model.cancel()
                                AudioServicesPlaySystemSound(1117)
                            } else {
                                model.clear()
                                AudioServicesPlaySystemSound(1118)
                            }
                            camera.isRunning.toggle()
                            updateTaskState()
                            hapticFeedback()
                        }
                    },
                    onSwitchCamera: {
                        camera.backCamera.toggle()
                        if !camera.backCamera, isTorchEnabled {
                            isTorchEnabled = false
                            camera.isTorchEnabled = false
                        }
                        if !camera.isRunning {
                            model.clear()
                            camera.isRunning = true
                            updateTaskState()
                            AudioServicesPlaySystemSound(1118)
                        }
                        hapticFeedback()
                    },
                    hapticFeedback: hapticFeedback
                )
                .opacity(hasAppeared ? 1 : 0)
                .animation(.easeInOut(duration: 0.7).delay(0.2), value: hasAppeared)

                Spacer()
            }
            .background(
                {
                    #if os(macOS)
                        Color(NSColor.windowBackgroundColor)
                    #else
                        Color.black
                    #endif
                }()
            )
            #if os(macOS)
            .controlSize(.regular)
            #endif
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                #if targetEnvironment(simulator)
                #else
                    #if os(macOS)
                        await camera.startAsync()
                        camera.setSampleBufferDelegate()
                        await model.load()
                    #else
                        if testDeviceCapability() {
                            await camera.startAsync()
                            camera.setSampleBufferDelegate()
                            await model.load()
                        }
                    #endif

                #endif
            }
            #if !os(macOS)
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
                // 移除 hasAppeared/videoAppeared 的设置，交给 VideoFrameView 的 .onAppear
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
                hasAppeared = false
                videoAppeared = false

                // Ensure speech is stopped when view disappears
                if SpeechSynthesizer.shared.isSpeaking {
                    SpeechSynthesizer.shared.stop()
                }
            }
            #endif
            .task {
                if Task.isCancelled {
                    return
                }
                await distributeVideoFrames()
            }
            .onChange(of: model.evaluationState) { oldValue, newValue in
                guard oldValue != newValue else { return }
                if oldValue == .processingPrompt && newValue == .generatingResponse {
                    SpeechSynthesizer.shared.spokenRange = nil
                }
                if newValue == .generatingResponse {
                    AudioServicesPlaySystemSound(1306)
                } else if newValue == .processingPrompt {
                    AudioServicesPlaySystemSound(1306)
                }
                withAnimation {
                    updateTaskState()
                }
            }
            .onChange(of: speechSynthesizer.isSpeaking) { _, _ in
                withAnimation {
                    updateTaskState()
                }
            }
            .onChange(of: speechSynthesizer.isProcessingSpeechQueue) { _, _ in
                withAnimation {
                    updateTaskState()
                }
            }
            .onChange(of: ocrProcessor.isProcessing) { _, _ in
                withAnimation {
                    updateTaskState()
                }
            }
            .onChange(of: model.loadState) { oldValue, newValue in
                guard oldValue != newValue else { return }
                withAnimation {
                    updateTaskState()
                }
            }
            .onChange(of: settingsManager.speechMode) { _, _ in
                // Stop any ongoing speech when switching speech modes
                if speechSynthesizer.isSpeaking {
                    speechSynthesizer.stop()
                }
            }
            .onChange(of: settingsManager.similarityThreshold) { _, newValue in
                // Update camera controller when similarity threshold changes
                camera.setSimilarityThreshold(Float(newValue))
            }
            .onChange(of: settingsManager.cameraPreset) { _, newValue in
                if isShowingSettings {
                    camera.setCameraPreset(newValue)
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    MenuSelector(selectedTask: $selectedTask)
                        .disabled(!camera.permissionGranted)
                    #if os(macOS)
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                    #endif
                }
                ToolbarItem(placement: toolbarItemPlacement) {
                    ToolbarControls(
                        isTorchEnabled: $isTorchEnabled,
                        isSpeaking: $speechSynthesizer.isSpeaking,
                        settingsManager: settingsManager,
                        cameraPermissionGranted: camera.permissionGranted,
                        toggleTorch: {
                            isTorchEnabled.toggle()
                            camera.isTorchEnabled = isTorchEnabled
                            hapticFeedback()
                        },
                        toggleSpeech: {
                            settingsManager.speechEnabled.toggle()
                            if !settingsManager.speechEnabled {
                                SpeechSynthesizer.shared.stop()
                            }
                            hapticFeedback()
                        },
                        openSettings: {
                            isShowingSettings.toggle()
                        }
                    )
                    #if os(macOS)
                    .buttonStyle(.bordered)
                    #endif
                }
                ToolbarItem(placement: .primaryAction) {
                    HStack {
                        Button(action: {
                            camera.switchToNextPreset()
                            hapticFeedback()
                        }) {
                            Text(settingsManager.cameraPreset.compactName)
                                .font(.system(size: 16, weight: .medium))
                            #if os(macOS)
                                .foregroundStyle(.primary)
                            #else
                                .foregroundStyle(.white)
                            #endif
                        }
                        .accessibilityLabel("Video quality: \(settingsManager.cameraPreset.compactName)")
                        .accessibilityHint("Double tap to switch video quality preset.")
                        .disabled(!camera.permissionGranted)
                        #if os(macOS)
                            .buttonStyle(.plain)
                        #endif
                        
                        Button {
                            isShowingSettings.toggle()
                        } label: {
                            Image(systemName: "gear.circle")
                                .font(.system(size: 16))
                            #if os(macOS)
                                .foregroundStyle(.primary)
                            #else
                                .foregroundStyle(.white)
                            #endif
                        }
                        .accessibilityLabel("Settings")
                        .accessibilityHint("Double tap to open settings.")
                        #if os(macOS)
                            .buttonStyle(.bordered)
                        #endif
                    }
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView(model: model, cameraController: camera)
            }
            #if os(iOS)
            .sheet(isPresented: $isShowingDeviceCapabilities) {
                if let details = deviceCapabilityDetails {
                    DeviceCapabilityView(details: details) {
                        Task {
                            await camera.startAsync()
                            camera.setSampleBufferDelegate()
                        }
                    }
                }
            }
            #endif
        }
    }

    /// Process OCR if enabled and enhance the prompt with detected text
    /// - Parameters:
    ///   - frame: The image frame to process
    ///   - originalPrompt: The original prompt text
    /// - Returns: Enhanced prompt with OCR text if available
    private func processOCRIfEnabled(frame: CVImageBuffer, originalPrompt: String) async -> (String,Bool) {
        guard settingsManager.ocrEnabled else { return (originalPrompt, false) }
        
        let detectedText = await ocrProcessor.recognizeText(from: frame)
        let formattedText = ocrProcessor.formatTextForPrompt(detectedText)
        
        print("OCR detected text: \(formattedText)")
        
        if !formattedText.isEmpty {
            return (formattedText, true)
        }
        return (originalPrompt, false)
    }

    func analyzeVideoFrames(_ frames: AsyncStream<CVImageBuffer>) async {
        for await frame in frames {
            guard camera.isRunning && model.loadState.isLoaded else {
                continue
            }

            // Wait for any pending speech to complete before processing next frame
            if SpeechSynthesizer.shared.isEnabled
                && SettingsManager.shared.speechMode == .synchronous
            {
                if SpeechSynthesizer.shared.isSpeakingOrProcessing {
                    continue
                }
            }

            let originalPrompt = "\(selectedTask.prompt) \(selectedTask.promptSuffix)"
            let (enhancedPrompt, handled) = await processOCRIfEnabled(frame: frame, originalPrompt: originalPrompt)
            
            let userInput = UserInput(
                prompt: .text(enhancedPrompt),
                images: handled ? [] : [.ciImage(CIImage(cvPixelBuffer: frame))]
            )
            // generate output for a frame and wait for generation to complete
            let t = await model.generate(userInput)
            _ = await t.result
            camera.markAnalysisCompleted()

            // Wait for speech to finish only in asynchronous mode
            if camera.isRunning && SpeechSynthesizer.shared.isEnabled
                && SettingsManager.shared.speechMode == .asynchronous
            {
                await SpeechSynthesizer.shared.speakAndWait(model.output)
            }
            do {
                try await Task.sleep(for: FRAME_DELAY)
            } catch { return }
        }
    }

    func distributeVideoFrames() async {
        // attach a stream to the camera -- this code will read this
        let frames = AsyncStream<CMSampleBuffer>(bufferingPolicy: .bufferingNewest(1)) {
            camera.attach(continuation: $0)
        }

        let (framesToDisplay, framesToDisplayContinuation) = AsyncStream.makeStream(
            of: CVImageBuffer.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        self.framesToDisplay = framesToDisplay

        // Only create analysis stream if in continuous mode
        let (framesToAnalyze, framesToAnalyzeContinuation) = AsyncStream.makeStream(
            of: CVImageBuffer.self,
            bufferingPolicy: .bufferingNewest(1)
        )

        // set up structured tasks (important -- this means the child tasks
        // are cancelled when the parent is cancelled)
        async let distributeFrames: () = {
            for await sampleBuffer in frames {
                if let frame = sampleBuffer.imageBuffer {
                    framesToDisplayContinuation.yield(frame)

                    // If frame is significant
                    if sampleBuffer.isSignificantChange {
                        framesToAnalyzeContinuation.yield(frame)
                    }
                }
            }

            // detach from the camera controller and feed to the video view
            await MainActor.run {
                self.framesToDisplay = nil
                self.camera.detatch()
            }

            framesToDisplayContinuation.finish()
            framesToAnalyzeContinuation.finish()
        }()

        // Only analyze frames if in continuous mode
        if selectedCameraType == .continuous {
            async let analyze: () = analyzeVideoFrames(framesToAnalyze)
            await distributeFrames
            await analyze
        } else {
            await distributeFrames
        }
    }

    /// Perform FastVLM inference on a single frame.
    /// - Parameter frame: The frame to analyze.
    func processSingleFrame(_ frame: CVImageBuffer) {
        // Reset Response UI (show spinner)
        Task { @MainActor in
            model.output = ""

            // Stop any ongoing speech when processing a new frame
            if speechSynthesizer.isSpeaking {
                speechSynthesizer.stop()
            }
        }

        // Post request to FastVLM and handle speech after completion
        Task {
            let originalPrompt = "\(selectedTask.prompt) \(selectedTask.promptSuffix)"
            let (enhancedPrompt, handled) = await processOCRIfEnabled(frame: frame, originalPrompt: originalPrompt)
            
            // If OCR direct output is enabled and we have OCR text, set it directly as output
            if handled && settingsManager.ocrDirectOutput {
                await MainActor.run {
                    model.output = enhancedPrompt
                }
            } else {
                // Construct request to model
                let userInput = UserInput(
                    prompt: .text(enhancedPrompt),
                    images: handled ? [] : [.ciImage(CIImage(cvPixelBuffer: frame))]
                )
                
                let task = await model.generate(userInput)
                _ = await task.result
            }

            // If speech is enabled and in asynchronous mode, speak after completion
            if SpeechSynthesizer.shared.isEnabled
                && SettingsManager.shared.speechMode == .asynchronous
            {
                await SpeechSynthesizer.shared.speakAndWait(model.output)
            }
        }
    }

    /// Provide haptic feedback
    func hapticFeedback() {
        #if !os(macOS)
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.prepare()
            generator.impactOccurred()
        #endif
    }

    #if os(iOS)
        private func testDeviceCapability() -> Bool {
            let capability = DeviceCapability.testAndFetchDetails()
            if !capability.performanceLevel.isSupported {
                deviceCapabilityDetails = capability
                isShowingDeviceCapabilities = true
                return false
            }
            return true
        }
    #endif
}

#Preview {
    ContentView()
}
