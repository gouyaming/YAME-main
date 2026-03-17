//
//  MenuSelector.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/16.
//

import SwiftUI

struct MenuSelector: View {
    @Binding var selectedTask: VisionTask
    @State private var showingAddTaskSheet = false
    @State private var showingManageTasksSheet = false
    @ObservedObject private var userTaskManager = VisionTask.userTaskManager

    var body: some View {
        Menu {
            // 系统预设任务
            ForEach(VisionTask.allTasks, id: \.self) { task in
                Button {
                    selectedTask = task
                } label: {
                    HStack {
                        Image(systemName: task.symbol ?? "questionmark.circle")
                        Text(task.name)
                    }
                }
                .accessibilityLabel(task.name)
            }
            
            // 用户自定义任务部分
            if !userTaskManager.userTasks.isEmpty {
                Divider()
                
                ForEach(userTaskManager.userTasks, id: \.self) { task in
                    Button {
                        selectedTask = task
                    } label: {
                        HStack {
                            Image(systemName: task.symbol ?? "questionmark.circle")
                            Text(task.name)
                        }
                    }
                    .accessibilityLabel(task.name)
                }
            }
            
            // 自定义任务管理区域
            Divider()
            
            Button {
                showingAddTaskSheet = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle")
                    Text("Add Custom Task")
                }
            }
            .accessibilityLabel("Add Custom Task")
            
            // 只有在有用户任务时才显示管理按钮
            if !userTaskManager.userTasks.isEmpty {
                Button {
                    showingManageTasksSheet = true
                } label: {
                    HStack {
                        Image(systemName: "gear")
                        Text("Manage Tasks")
                    }
                }
                .accessibilityLabel("Manage Custom Tasks")
            }
            
        } label: {
            if let selectedTaskIcon = selectedTask.symbol {
                Image(systemName: selectedTaskIcon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
            }
        }
        .accessibilityLabel("Change vision task type. Current task is \(selectedTask.name)")
        .onChange(of: userTaskManager.userTasks) { _, newTasks in
            // 如果当前选中的任务是用户任务且已被删除，切换到默认任务
            if selectedTask.provider == .user && !newTasks.contains(selectedTask) {
                selectedTask = VisionTask.describeImage
            }
        }
        .sheet(isPresented: $showingAddTaskSheet) {
            AddCustomTaskView { newTask in
                VisionTask.addUserTask(newTask)
                selectedTask = newTask
            }
        }
        .sheet(isPresented: $showingManageTasksSheet) {
            CustomTaskManagerView()
        }
    }
}
