//
//  ModelParametersView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/30.
//

import SwiftUI

struct ModelParametersView: View {
    @Bindable var model: FastVLMModel
    @ObservedObject private var settingsManager = SettingsManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showingRestartGuide = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Generation Parameters")) {
                    // Temperature Setting
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "thermometer")
                            Text("Temperature")
                            Spacer()
                            Text(String(format: "%.1f", settingsManager.temperature))
                                .foregroundStyle(.secondary)
                        }
                        
                        Slider(
                            value: $settingsManager.temperature,
                            in: 0.1...2.0,
                            step: 0.1
                        ) {
                            Text("Temperature")
                        } minimumValueLabel: {
                            Text("0.1")
                                .font(.caption)
                        } maximumValueLabel: {
                            Text("2.0")
                                .font(.caption)
                        }
                        
                        Text("Lower values make output more focused and deterministic")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    // Top-P Setting
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "target")
                            Text("Top-P")
                            Spacer()
                            Text(String(format: "%.2f", settingsManager.topP))
                                .foregroundStyle(.secondary)
                        }
                        
                        Slider(
                            value: $settingsManager.topP,
                            in: 0.1...1.0,
                            step: 0.05
                        ) {
                            Text("Top-P")
                        } minimumValueLabel: {
                            Text("0.1")
                                .font(.caption)
                        } maximumValueLabel: {
                            Text("1.0")
                                .font(.caption)
                        }
                        
                        Text("Controls diversity of word selection")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    // Repetition Penalty Setting
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "repeat")
                            Text("Repetition Penalty")
                            Spacer()
                            Text(String(format: "%.2f", settingsManager.repetitionPenalty))
                                .foregroundStyle(.secondary)
                        }
                        
                        Slider(
                            value: $settingsManager.repetitionPenalty,
                            in: 1.0...2.0,
                            step: 0.1
                        ) {
                            Text("Repetition Penalty")
                        } minimumValueLabel: {
                            Text("1.0")
                                .font(.caption)
                        } maximumValueLabel: {
                            Text("2.0")
                                .font(.caption)
                        }
                        
                        Text("Higher values reduce repetitive text")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section(header: Text("Output Control")) {
                    // Max Tokens Setting
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "number")
                            Text("Max Tokens")
                            Spacer()
                            Text("\(settingsManager.maxTokens)")
                                .foregroundStyle(.secondary)
                        }
                        
                        Slider(
                            value: Binding(
                                get: { Double(settingsManager.maxTokens) },
                                set: { settingsManager.maxTokens = Int($0) }
                            ),
                            in: 50...500,
                            step: 10
                        ) {
                            Text("Max Tokens")
                        } minimumValueLabel: {
                            Text("50")
                                .font(.caption)
                        } maximumValueLabel: {
                            Text("500")
                                .font(.caption)
                        }
                        
                        Text("Maximum length of generated response")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Section(footer: Text("Restart the app for parameter changes to take effect")) {
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: "info.circle")
                                .foregroundColor(.orange)
                            Text("Changes require restart")
                            Spacer()
                        }
                        .foregroundColor(.orange)
                        
                        Button {
                            showRestartGuidance()
                        } label: {
                            HStack {
                                Image(systemName: "arrow.clockwise")
                                Text("How to restart app")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .foregroundColor(.blue)
                    }
                }
                
                Section(header: Text("Reset")) {
                    Button {
                        resetToDefaults()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Reset to Defaults")
                        }
                    }
                    .foregroundColor(.blue)
                }
            }
            .navigationTitle("Model Parameters")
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
        }
        .sheet(isPresented: $showingRestartGuide) {
            RestartGuideView()
        }
        #if os(macOS)
        .formStyle(.grouped)
        #endif
    }
    
    private func showRestartGuidance() {
        showingRestartGuide = true
    }
    
    private func resetToDefaults() {
        settingsManager.temperature = 0.2
        settingsManager.topP = 0.9
        settingsManager.repetitionPenalty = 1.2
        settingsManager.maxTokens = 120
    }
}

struct RestartGuideView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "arrow.clockwise.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                
                Text("Restart Required")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                VStack(alignment: .leading, spacing: 16) {
                    Text("To apply parameter changes, please restart YAME:")
                        .multilineTextAlignment(.center)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "1.circle.fill")
                                .foregroundColor(.blue)
                            Text("Close YAME completely")
                        }
                        
                        HStack {
                            Image(systemName: "2.circle.fill")
                                .foregroundColor(.blue)
                            Text("Reopen YAME from home screen")
                        }
                        
                        HStack {
                            Image(systemName: "3.circle.fill")
                                .foregroundColor(.blue)
                            Text("New parameters will be active")
                        }
                    }
                    .padding(.horizontal)
                }
                
                Button {
                    #if os(iOS)
                        exit(0)
                    #else
                        NSApplication.shared.terminate(nil)
                    #endif
                } label: {
                    HStack {
                        Image(systemName: "power")
                        Text("Close App Now")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .padding(.horizontal)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Restart Guide")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .automatic) {
                        Button("Later") {
                            dismiss()
                        }
                    }
                }
        }
    }
}

#Preview {
    ModelParametersView(model: FastVLMModel())
}
