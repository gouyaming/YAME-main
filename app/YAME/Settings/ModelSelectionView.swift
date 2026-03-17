//
//  ModelSelectionView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/30.
//

import SwiftUI

struct ModelSelectionView: View {
    @Bindable var model: FastVLMModel
    @ObservedObject private var settingsManager = SettingsManager.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var errorMessage: String?
    @State private var lastSelectedModelType: FastVLMModelType = .small
    @State private var deletingModelType: FastVLMModelType?
    
    var body: some View {
        NavigationStack {
            Form {
                Picker("Available Models", selection: $settingsManager.selectedModelType) {
                    HStack {
                        Image(systemName: FastVLMModelType.small.symbol)
                        Text(LocalizedStringKey(FastVLMModelType.small.size))
                        Text("(Built-in)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .tag(FastVLMModelType.small)
                    ForEach(downloadableModels) { modelType in
                        downloadableModelRow(modelType)
                            .tag(modelType)
                    }
                }
                .pickerStyle(.inline)
                .onChange(of: settingsManager.selectedModelType) { oldValue, newValue in
                    lastSelectedModelType = oldValue
                    guard oldValue != newValue else { return }
                    guard newValue.isInstalled || newValue.hasAvailableDiskSpace else {
                        errorMessage = "Not enough space.".localized()
                        return
                    }
                    Task { @MainActor in
                        await model.load(newValue.configuration, forceReload: true)
                    }
                }

                Section(header: Text("Model Information")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Model Comparison")
                            .font(.headline)
                        
                        HStack {
                            Text("Small (Built-in)")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Spacer()
                            Text("Fast, Basic")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        if downloadableModels.contains(.medium) {
                            HStack {
                                Text("Medium")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                Text("Balanced")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        #if os(macOS)
                            if downloadableModels.contains(.large) {
                                HStack {
                                    Text("Large")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Spacer()
                                    Text("High Quality")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        #endif
                    }
                }
            }
            .navigationTitle("Model Selection")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .automatic) {
                        Button("Done") {
                            dismiss()
                        }
                    }
                }
                .alert(item: $errorMessage) { message in
                    Alert(
                        title: Text(message),
                        dismissButton: .default(
                            Text("OK"),
                            action: {
                                settingsManager.selectedModelType = lastSelectedModelType
                            }
                        )
                    )
                }
            #if os(macOS)
                .formStyle(.grouped)
            #endif
        }
    }
    
    func downloadableModelRow(_ modelType: FastVLMModelType) -> some View {
        HStack {
            Image(systemName: modelType.symbol)
            VStack {
                HStack {
                    Text(LocalizedStringKey(modelType.size))
                    let isSelected = settingsManager.selectedModelType == modelType
                    let isInstalled = modelType.isInstalled
                    let fileSizeText: LocalizedStringKey =
                        "(Download required, \(String(format: "%.1f", modelType.fileSizeInGB)) GB)"
                    if isSelected {
                        switch model.loadState {
                        case .loaded:
                            Text("(Installed)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        case let .loading(progress) where !isInstalled:
                            ProgressView(
                                value: progress.fractionCompleted,
                                total: 1.0
                            )
                            .progressViewStyle(.linear)
                            .padding(.horizontal, 4)
                        case .idle, .failed, .loading:
                            if isInstalled {
                                Text("Loading")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else {
                                Text(fileSizeText)
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                        }
                    } else {
                        if isInstalled {
                            Text("(Installed)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else {
                            if let deletingModelType, deletingModelType == modelType {
                                Text("Deleting")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            } else {
                                Text(fileSizeText)
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    Spacer()
                }
                if settingsManager.selectedModelType == modelType {
                    if let error = model.loadState.error,
                       (error as? FastVLMModelError) != FastVLMModelError.modelIsLoading
                    {
                        Button {
                            Task {
                                await model.load(
                                    modelType.configuration,
                                    forceReload: true,
                                    useOfflineMode: false
                                )
                            }
                        } label: {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.red)
                                Text(error.localizedDescription)
                                    .multilineTextAlignment(.leading)
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                            Image(systemName: "arrow.clockwise")
                                .foregroundColor(.blue)
                            Spacer()
                        }
                    }
                }
            }
        }
        .disabled(deletingModelType == modelType)
        .contextMenu {
            Button {
                deleteModel(modelType)
            } label: {
                HStack {
                    Image(systemName: "trash")
                    Text("Delete Model")
                }
            }
        }
    }
    
    private func deleteModel(_ modelType: FastVLMModelType) {
        if settingsManager.selectedModelType == modelType {
            settingsManager.selectedModelType = .small
        }
        withAnimation {
            deletingModelType = modelType
        }
        Task {
            await model.deleteModel(modelType)
            withAnimation {
                deletingModelType = nil
            }
        }
    }
    
    private var downloadableModels: [FastVLMModelType] {
        #if os(macOS)
            [FastVLMModelType.medium, .large]
        #else
            [FastVLMModelType.medium]
        #endif
    }
}

#Preview {
    ModelSelectionView(model: FastVLMModel())
}
