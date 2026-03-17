//
//  AddCustomTaskView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/7/7.
//

import SwiftUI

struct AddCustomTaskView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var taskName: String = ""
    @State private var taskPrompt: String = ""
    @State private var taskPromptSuffix: String = ""
    @State private var selectedSymbol: String = "questionmark.circle"
    
    let onSave: (VisionTask) -> Void
    
    private let availableSymbols = [
        "questionmark.circle", "star", "heart", "camera", "doc.text",
        "magnifyingglass", "lightbulb", "gear", "flag", "bookmark",
        "tag", "folder", "person", "phone", "mail"
    ]
    
    // Computed properties for adaptive layout
    private var gridColumns: Int {
        #if os(macOS)
        return 6
        #else
        return 5
        #endif
    }
    
    private var iconSize: CGFloat {
        #if os(macOS)
        return 38
        #else
        return 44
        #endif
    }
    
    private var formWidth: CGFloat? {
        #if os(macOS)
        return 500
        #else
        return nil
        #endif
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Task Details".localized()) {
                    TextField("Task Name".localized(), text: $taskName)
                        #if os(macOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                    
                    TextField("Main Prompt".localized(), text: $taskPrompt, axis: .vertical)
                        .lineLimit(3...6)
                        #if os(macOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                    
                    TextField("Prompt Suffix (Optional)".localized(), text: $taskPromptSuffix, axis: .vertical)
                        .lineLimit(2...4)
                        #if os(macOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                }
                
                Section("Icon".localized()) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: gridColumns), spacing: 12) {
                        ForEach(availableSymbols, id: \.self) { symbol in
                            Button {
                                selectedSymbol = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title2)
                                    .foregroundStyle(selectedSymbol == symbol ? .blue : .secondary)
                                    .frame(width: iconSize, height: iconSize)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(selectedSymbol == symbol ? Color.blue.opacity(0.1) : Color.clear)
                                            .stroke(selectedSymbol == symbol ? Color.blue : Color.clear, lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                            #if os(macOS)
                            .onHover { isHovered in
                                // Optional: Add hover effect for macOS
                            }
                            #endif
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            #if os(macOS)
            .frame(width: formWidth)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Add Custom Task".localized())
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                #if os(macOS)
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel".localized()) {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save".localized()) {
                        let newTask = VisionTask(
                            name: taskName,
                            prompt: taskPrompt,
                            promptSuffix: taskPromptSuffix,
                            symbol: selectedSymbol,
                            provider: .user
                        )
                        onSave(newTask)
                        dismiss()
                    }
                    .disabled(taskName.isEmpty || taskPrompt.isEmpty)
                    .keyboardShortcut(.return, modifiers: .command)
                }
                #else
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel".localized()) {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save".localized()) {
                        let newTask = VisionTask(
                            name: taskName,
                            prompt: taskPrompt,
                            promptSuffix: taskPromptSuffix,
                            symbol: selectedSymbol,
                            provider: .user
                        )
                        onSave(newTask)
                        dismiss()
                    }
                    .disabled(taskName.isEmpty || taskPrompt.isEmpty)
                }
                #endif
            }
        }
        #if os(macOS)
        .frame(minWidth: 500, minHeight: 400)
        #endif
    }
}

#Preview {
    AddCustomTaskView { _ in }
}