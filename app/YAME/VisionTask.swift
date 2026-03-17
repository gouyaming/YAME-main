//
//  Promts.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import SwiftUI

// 用户任务管理器
class UserTaskManager: ObservableObject {
    @AppStorage("UserVisionTasks") private var userTasksData: Data = Data()
    
    @Published var userTasks: [VisionTask] = [] {
        didSet {
            saveUserTasks()
        }
    }
    
    init() {
        loadUserTasks()
    }
    
    private func loadUserTasks() {
        if let tasks = try? JSONDecoder().decode([VisionTask].self, from: userTasksData) {
            userTasks = tasks
        }
    }
    
    private func saveUserTasks() {
        if let data = try? JSONEncoder().encode(userTasks) {
            userTasksData = data
        }
    }
    
    func addTask(_ task: VisionTask) {
        userTasks.append(task)
    }
    
    func removeTask(_ task: VisionTask) {
        userTasks.removeAll { $0.id == task.id }
    }
    
    func updateTask(_ task: VisionTask) {
        if let index = userTasks.firstIndex(where: { $0.id == task.id }) {
            userTasks[index] = task
        }
    }
}

struct VisionTask: Codable, Identifiable, Hashable {
    var id: String {
        name
    }

    enum Provider: String, Codable {
        case system
        case user
    }

    var name: String
    var prompt: String
    var promptSuffix: String = ""
    var symbol: String?
    var provider: Provider

}

extension VisionTask {
    static let describeImage = VisionTask(
        name: "Describe Image".localized(),
        prompt: "Describe the scene concisely for a visually impaired user.".localized(),
//        promptSuffix: "What are the main objects in the image and where are they located?".localized(),
        symbol: "eye",
        provider: .system
    )

    ///Identify rock paper scissors
    static let rockPaperScissors = VisionTask(
        name: "Rock Paper Scissors".localized(),
        prompt: "Identify the hand gesture in the image.".localized(),
        promptSuffix: "Output should be one of 'rock', 'paper', or 'scissors'.".localized(),
        symbol: "hand.wave",
        provider: .system
    )

    ///Recognize text
    static let recognizeText = VisionTask(
        name: "Recognize Text".localized(),
        prompt: "Recognize the text in the image.".localized(),
        promptSuffix: "Output only the text in the image.".localized(),
        symbol: "doc.plaintext",
        provider: .system
    )

    ///Identify traffic signal, provide all information
    static let identifyTrafficSignal = VisionTask(
        name: "Identify Traffic Signal".localized(),
        prompt: "Identify visible traffic signs, road markings, or crosswalks in the scene.".localized(),
//        promptSuffix: "Does the traffic scene appear safe or risky? Explain why.".localized(),
        symbol: "car",
        provider: .system
    )

    ///Facial expression
    static let facialExpression = VisionTask(
        name: "Identify Facial Expression".localized(),
        prompt: "Identify the facial expression in the image.".localized(),
        promptSuffix: "Output should be short and concise.".localized(),
        symbol: "face.smiling",
        provider: .system
    )

    static let allTasks: [VisionTask] = [
        describeImage,
        identifyTrafficSignal,
        recognizeText,
        facialExpression,
    ]
    
    // 使用全局的用户任务管理器
    static let userTaskManager = UserTaskManager()
    
    static var userTasks: [VisionTask] {
        return userTaskManager.userTasks
    }
    
    static var allTasksIncludingUser: [VisionTask] {
        return allTasks + userTasks
    }
    
    static func addUserTask(_ task: VisionTask) {
        userTaskManager.addTask(task)
    }
    
    static func removeUserTask(_ task: VisionTask) {
        userTaskManager.removeTask(task)
    }
    
    static func updateUserTask(_ task: VisionTask) {
        userTaskManager.updateTask(task)
    }
}

enum VisionTaskState: String, CaseIterable {
    case loading
    case loadFailed = "Load Model Failed"
    case idle
    case ocr = "Reading Text"
    case seeing
    case thinking
    case speaking
    case paused

    var foregroundColor: Color {
        switch self {
        case .loading, .idle, .ocr, .seeing, .paused:
            return .white
        case .loadFailed:
            return Color.white
        case .thinking:
            return Color.white
        case .speaking:
            return Color.white
        }
    }

    var backgroundColor: Color {
        switch self {
        case .loading:
            return .secondary.opacity(0.5)
        case .loadFailed:
            return Color.red
        case .idle:
            return .secondary.opacity(0.5)
        case .ocr:
            return Color.purple.opacity(0.7)
        case .seeing:
            return Color.blue.opacity(0.7)
        case .thinking:
            return Color.orange.opacity(0.7)
        case .speaking:
            return Color.green.opacity(0.7)
        case .paused:
            return Color.gray.opacity(0.5)
        }
    }

    var symbolName: String {
        switch self {
        case .loading:
            return ""
        case .loadFailed:
            return "exclamationmark.triangle.fill"
        case .idle:
            return "clock.fill"
        case .ocr:
            return "text.viewfinder"
        case .seeing:
            return "eye.fill"
        case .thinking:
            return "brain.fill"
        case .speaking:
            return "waveform.circle.fill"
        case .paused:
            return "pause.fill"
        }
    }
}


extension String {

    public func localized() -> String {
        return NSLocalizedString(self, comment: "")
    }

}
