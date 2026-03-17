//
//  CustomTaskManagerView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/7/7.
//

import SwiftUI

struct CustomTaskManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var userTaskManager = VisionTask.userTaskManager
    @State private var editingTask: VisionTask?
    @State private var showingEditSheet = false
    
    var body: some View {
        NavigationView {
            List {
                if userTaskManager.userTasks.isEmpty {
                    ContentUnavailableView(
                        "No Custom Tasks",
                        systemImage: "list.bullet.clipboard",
                        description: Text("You haven't created any custom vision tasks yet.")
                    )
                } else {
                    ForEach(userTaskManager.userTasks, id: \.id) { task in
                        TaskRowView(task: task) {
                            editingTask = task
                            showingEditSheet = true
                        }
                    }
                    .onDelete(perform: deleteTask)
                }
            }
            .navigationTitle("Custom Tasks")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                #if os(macOS)
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .accessibilityLabel("Close the custom task manager")
                }
                
                #else
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                    .accessibilityLabel("Close the custom task manager")
                }
                
                if !userTaskManager.userTasks.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        EditButton()
                    }
                }
                #endif
            }
            .onAppear {
                userTaskManager.objectWillChange.send()
            }
            .sheet(isPresented: $showingEditSheet) {
                if let task = editingTask {
                    EditCustomTaskView(task: task) { updatedTask in
                        VisionTask.updateUserTask(updatedTask)
                        userTaskManager.objectWillChange.send()
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 600, minHeight: 400)
        #endif
    }
    
    private func deleteTask(at offsets: IndexSet) {
        for index in offsets {
            let task = userTaskManager.userTasks[index]
            userTaskManager.removeTask(task)
        }
    }
}

struct TaskRowView: View {
    let task: VisionTask
    let onEdit: () -> Void
    
    var body: some View {
        HStack {
            Image(systemName: task.symbol ?? "questionmark.circle")
                .foregroundStyle(.blue)
                .frame(width: 24)
                .accessibilityHidden(true)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(task.name)
                    .font(.headline)
                    .accessibilityLabel("Task name: \(task.name)")
                
                Text(task.prompt)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityLabel("Prompt: \(task.prompt)")
                
                if !task.promptSuffix.isEmpty {
                    Text("Suffix: \(task.promptSuffix)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .accessibilityLabel("Suffix: \(task.promptSuffix)")
                }
            }
            
            Spacer()
            
            Button("Edit") {
                onEdit()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.small)
            .accessibilityLabel("Edit task \(task.name)")
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Task: \(task.name), Prompt: \(task.prompt)\(task.promptSuffix.isEmpty ? "" : ", Suffix: \(task.promptSuffix)")")
    }
}

struct EditCustomTaskView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var taskName: String
    @State private var taskPrompt: String
    @State private var taskPromptSuffix: String
    @State private var selectedSymbol: String
    
    let originalTask: VisionTask
    let onSave: (VisionTask) -> Void
    
    init(task: VisionTask, onSave: @escaping (VisionTask) -> Void) {
        self.originalTask = task
        self.onSave = onSave
        self._taskName = State(initialValue: task.name)
        self._taskPrompt = State(initialValue: task.prompt)
        self._taskPromptSuffix = State(initialValue: task.promptSuffix)
        self._selectedSymbol = State(initialValue: task.symbol ?? "questionmark.circle")
    }
    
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
                Section("Task Details") {
                    TextField("Task Name", text: $taskName)
                        #if os(macOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                        .accessibilityLabel("Task name input field")
                        .accessibilityHint("Enter the name of the task")
                    TextField("Main Prompt", text: $taskPrompt, axis: .vertical)
                        .lineLimit(3...6)
                        #if os(macOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                        .accessibilityLabel("Main prompt input field")
                        .accessibilityHint("Enter the main prompt for the task")
                    TextField("Prompt Suffix (Optional)", text: $taskPromptSuffix, axis: .vertical)
                        .lineLimit(2...4)
                        #if os(macOS)
                        .textFieldStyle(.roundedBorder)
                        #endif
                        .accessibilityLabel("Prompt suffix input field")
                        .accessibilityHint("Enter an optional suffix for the task prompt")
                }
                
                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: gridColumns), spacing: 16) {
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
                            .accessibilityLabel("Select icon \(symbol)")
                            .accessibilityHint(selectedSymbol == symbol ? "Currently selected" : "Tap to select this icon")
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            #if os(macOS)
            .frame(width: formWidth)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Edit Task")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                #if os(macOS)
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let updatedTask = VisionTask(
                            name: taskName,
                            prompt: taskPrompt,
                            promptSuffix: taskPromptSuffix,
                            symbol: selectedSymbol,
                            provider: .user
                        )
                        onSave(updatedTask)
                        dismiss()
                    }
                    .disabled(taskName.isEmpty || taskPrompt.isEmpty)
                    .keyboardShortcut(.return, modifiers: .command)
                }
                #else
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        let updatedTask = VisionTask(
                            name: taskName,
                            prompt: taskPrompt,
                            promptSuffix: taskPromptSuffix,
                            symbol: selectedSymbol,
                            provider: .user
                        )
                        onSave(updatedTask)
                        dismiss()
                    }
                    .disabled(taskName.isEmpty || taskPrompt.isEmpty)
                }
                #endif
            }
            .frame(width: formWidth)
        }
        #if os(macOS)
        .frame(minWidth: 500, minHeight: 400)
        #endif
    }
}

#Preview {
    CustomTaskManagerView()
}
