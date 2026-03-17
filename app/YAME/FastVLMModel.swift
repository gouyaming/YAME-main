//
//  FastVLMModel.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import CoreImage
import FastVLM
import Foundation
import Hub
import MLX
import MLXLMCommon
import MLXRandom
import MLXVLM

public enum FastVLMModelError: Error {
    case modelIsLoading
}

@Observable
@MainActor
class FastVLMModel {
    public var running = false
    public var modelInfo = ""
    public var output = ""
    public var promptTime: String = ""

    enum LoadState: Equatable {
        case idle
        case loading(Progress)
        case loaded(ModelContainer)
        case failed(Error)

        var isLoading: Bool {
            switch self {
            case .loading:
                return true
            default:
                return false
            }
        }

        var isLoaded: Bool {
            switch self {
            case .loaded:
                return true
            default:
                return false
            }
        }

        var error: Error? {
            switch self {
            case .failed(let error):
                return error
            default:
                return nil
            }
        }

        static func == (lhs: LoadState, rhs: LoadState) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle):
                return true
            case (.loading(let lhsProgress), .loading(let rhsProgress)):
                return lhsProgress == rhsProgress
            case (.loaded(let lhsContainer), .loaded(let rhsContainer)):
                return lhsContainer === rhsContainer
            case (.failed(let lhsError), .failed(let rhsError)):
                return lhsError.localizedDescription == rhsError.localizedDescription
            default:
                return false
            }
        }
    }

    public private(set) var modelConfiguration: ModelConfiguration

    /// parameters controlling the output
    // Generation parameters are read once at initialization
    private let generateParameters: GenerateParameters
    
    // Max tokens is read once at initialization
    private let maxTokens: Int

    /// update the display every N tokens -- 4 looks like it updates continuously
    /// and is low overhead.  observed ~15% reduction in tokens/s when updating
    /// on every token
    let displayEveryNTokens = 4

    public var loadState = LoadState.idle
    private var currentTask: Task<Void, Never>?

    enum EvaluationState: String, CaseIterable {
        case idle = "Idle"
        case processingPrompt = "Processing Prompt"
        case generatingResponse = "Generating Response"
    }

    public var evaluationState = EvaluationState.idle

    public init(configuration: ModelConfiguration = .local) {
        self.modelConfiguration = configuration
        self.generateParameters = GenerateParameters(
            temperature: Float(SettingsManager.shared.temperature),
            topP: Float(SettingsManager.shared.topP),
            repetitionPenalty: Float(SettingsManager.shared.repetitionPenalty)
        )
        self.maxTokens = SettingsManager.shared.maxTokens
        FastVLM.register(modelFactory: VLMModelFactory.shared)
    }

    private var downloadingModelConfigurations: [ModelConfiguration] = []

    private func _load(
        _ configuration: ModelConfiguration = .local, forceReload: Bool = false,
        useOfflineMode: Bool? = nil
    ) async throws -> ModelContainer {
        if forceReload {
            loadState = .idle
        }

        modelConfiguration = configuration

        switch loadState {
        case .idle:
            if downloadingModelConfigurations.contains(configuration) {
                print("Model is already downloading: \(configuration.name)")
                Task { @MainActor in
                    self.loadState = .loading(Progress(totalUnitCount: 0))
                }
                throw FastVLMModelError.modelIsLoading
            }
            downloadingModelConfigurations.append(configuration)

            // limit the buffer cache
            MLX.GPU.set(cacheLimit: 20 * 1024 * 1024)

            print("Loading model: \(configuration.name)")
            Task { @MainActor in
                self.loadState = .loading(Progress(totalUnitCount: 0))
            }

            let hub = HubApi(useOfflineMode: useOfflineMode ?? configuration.isInstalled)

            let modelContainer = try await VLMModelFactory.shared.loadContainer(
                hub: hub,
                configuration: configuration
            ) {
                [configuration] progress in
                Task { @MainActor in
                    guard configuration == self.modelConfiguration else {
                        print(
                            "Former Task is downloading \(configuration.name): \(Int(progress.fractionCompleted * 100))%"
                        )
                        return
                    }
                    self.loadState = .loading(progress)
                    let log =
                        "Downloading \(configuration.name): \(Int(progress.fractionCompleted * 100))%"
                    print(log)
                    self.modelInfo = log
                }
            }
            modelInfo = "Loaded"
            loadState = .loaded(modelContainer)
            let configuration = await modelContainer.configuration
            downloadingModelConfigurations.removeAll { $0 == configuration }
            UserDefaults.standard.set(true, forKey: "\(configuration.name)")

            print("Loaded model: \(configuration.name)")
            return modelContainer
        case .loading:
            // if the model is loading, return the local model container
            throw FastVLMModelError.modelIsLoading
        case .loaded(let modelContainer):
            return modelContainer
        case .failed(let error):
            throw error
        }
    }

    public func load(
        _ configuration: ModelConfiguration? = nil, forceReload: Bool = false,
        useOfflineMode: Bool? = nil
    ) async {
        do {
            _ = try await _load(
                configuration ?? modelConfiguration, forceReload: forceReload,
                useOfflineMode: useOfflineMode
            )
        } catch {
            if let configuration, downloadingModelConfigurations.contains(configuration) {
                downloadingModelConfigurations.removeAll { $0 == configuration }
            }
            modelInfo = "Error loading model: \(error)"
            loadState = .failed(error)
        }
    }

    public func deleteModel(_ type: FastVLMModelType) async {
        // downloaded model directory example: Documents/huggingface/models/gougouyaming/fastvlm_0.5b
        let modelDirectoryPath = "huggingface/models/\(type.hubID)"

        let documentDirectory = FileManager.default.urls(
            for: .documentDirectory, in: .userDomainMask
        ).first!

        let modelDirectoryURL = documentDirectory.appendingPathComponent(modelDirectoryPath)

        do {
            try FileManager.default.removeItem(at: modelDirectoryURL)
            print("Model directory deleted successfully.")
            UserDefaults.standard.set(false, forKey: type.hubID)
        } catch {
            print("Error deleting model directory: \(error)")
        }
    }

    public func generate(_ userInput: UserInput) async -> Task<Void, Never> {
        if let currentTask, running {
            return currentTask
        }

        running = true

        // Cancel any existing task
        currentTask?.cancel()

        // Create new task and store reference
        let task = Task {
            do {
                let modelContainer = try await _load(modelConfiguration)

                // each time you generate you will get something new
                MLXRandom.seed(UInt64(Date.timeIntervalSinceReferenceDate * 1000))

                // Check if task was cancelled
                if Task.isCancelled { return }

                let result = try await modelContainer.perform { context in
                    // Measure the time it takes to prepare the input

                    Task { @MainActor in
                        evaluationState = .processingPrompt
                    }

                    #if DEBUG
                        let llmStart = Date()
                    #endif
                    let input = try await context.processor.prepare(input: userInput)

                    var seenFirstToken = false

                    // FastVLM generates the output
                    let result = try MLXLMCommon.generate(
                        input: input, parameters: generateParameters, context: context
                    ) { tokens in
                        // Check if task was cancelled
                        if Task.isCancelled {
                            return .stop
                        }

                        if !seenFirstToken {
                            seenFirstToken = true

                            // produced first token, update the time to first token,
                            // the processing state and start displaying the text
                            #if DEBUG
                                let llmDuration = Date().timeIntervalSince(llmStart)
                            #endif
                            let text = context.tokenizer.decode(tokens: tokens)
                            Task { @MainActor in
                                evaluationState = .generatingResponse
                                self.output = text
                                #if DEBUG
                                    self.promptTime = "\(Int(llmDuration * 1000)) ms"
                                #endif

                                // Start incremental speech if enabled
                                if SpeechSynthesizer.shared.isEnabled
                                    && SettingsManager.shared.speechMode == .synchronous
                                {
                                    SpeechSynthesizer.shared.startIncrementalSpeech()
                                    SpeechSynthesizer.shared.speakIncremental(text)
                                }
                            }
                        }

                        // Show the text in the view as it generates
                        if tokens.count % displayEveryNTokens == 0 {
                            let text = context.tokenizer.decode(tokens: tokens)

                            // Use detached task to avoid blocking generation
                            Task.detached { @MainActor in
                                self.output = text

                                if SpeechSynthesizer.shared.isEnabled
                                    && SettingsManager.shared.speechMode == .synchronous
                                {
                                    SpeechSynthesizer.shared.speakIncremental(text)
                                }
                            }
                        }

                        if tokens.count >= maxTokens {
                            return .stop
                        } else {
                            return .more
                        }
                    }

                    // Return the duration of the LLM and the result
                    return result
                }

                // Check if task was cancelled before updating UI
                if !Task.isCancelled {
                    self.output = result.output

                    // For synchronous mode, speak any remaining text at the end
                    if SpeechSynthesizer.shared.isEnabled
                        && SettingsManager.shared.speechMode == .synchronous
                    {
                        // Make sure we speak any remaining text that wasn't spoken during generation
                        SpeechSynthesizer.shared.speakIncremental(result.output)
                    }

                    // Only stop speech if we're not in synchronous mode
                    if SettingsManager.shared.speechMode != .synchronous {
                        SpeechSynthesizer.shared.stop()
                    }
                }

            } catch {
                if loadState.isLoading {
                    loadState = .failed(error)
                }
                if !Task.isCancelled {
                    output = "Failed: \(error)"
                }
            }

            if evaluationState == .generatingResponse {
                evaluationState = .idle
            }

            running = false
        }

        currentTask = task
        return task
    }

    public func cancel() {
        currentTask?.cancel()
        currentTask = nil
        running = false
        // Always stop speech when cancelling generation, regardless of mode
        SpeechSynthesizer.shared.stop()
    }

    public func clear() {
        output = ""
        promptTime = ""
    }
}

public extension ModelConfiguration {
    static let local = FastVLM.modelConfiguration

    var isInstalled: Bool {
        switch id {
        case .id(let string):
            return UserDefaults.standard.bool(forKey: string)
        case .directory:
            return true
        }
    }
}

extension ModelConfiguration: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        switch id {
        case .id(let string):
            hasher.combine(string)
        case .directory(let url):
            hasher.combine(url.absoluteString)
        }
    }

    public static func == (lhs: ModelConfiguration, rhs: ModelConfiguration) -> Bool {
        switch (lhs.id, rhs.id) {
        case (.id(let lhsString), .id(let rhsString)):
            return lhsString == rhsString
        case (.directory(let lhsURL), .directory(let rhsURL)):
            return lhsURL == rhsURL
        default:
            return false
        }
    }
}
