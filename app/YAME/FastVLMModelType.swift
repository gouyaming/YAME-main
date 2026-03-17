//
//  FastVLMModelType.swift
//  FastVLM
//
//  Created by Gougouyaming on 2025/5/20.
//

import Foundation
import MLXLMCommon

public enum FastVLMModelType: String, CaseIterable, CustomStringConvertible, Identifiable {
    case small
    case medium
    case large
    
    var symbol: String {
        switch self {
        case .small:
            return "s.circle.fill"
        case .medium:
            return "m.circle.fill"
        case .large:
            return "l.circle.fill"
        }
    }
    
    var size: String {
        switch self {
        case .small:
            return "0.5b"
        case .medium:
            return "1.5b"
        case .large:
            return "7b"
        }
    }
    
    public var description: String {
        "fastvlm_\(size)"
    }
    
    var architecture: String {
        switch self {
        case .small:
            return "llava-fastvithd_0.5b_stage3_llm.fp16"
        case .medium:
            return "llava-fastvithd_1.5b_stage3_llm.int8"
        case .large:
            return "llava-fastvithd_7b_stage3_llm.int4"
        }
    }
    
    var hubID: String {
        "gougouyaming/\(description)"
    }
    
    var configuration: ModelConfiguration {
        switch self {
        case .small:
            return .local
        case .medium, .large:
            return ModelConfiguration(id: hubID)
        }
    }
    
    public var id: String {
        rawValue
    }
    
    var isInstalled: Bool {
        switch self {
        case .small:
            true
        case .medium, .large:
            UserDefaults.standard.bool(forKey: hubID)
        }
    }
    
    var fileSizeInBytes: Int64 {
        switch self {
        case .small:
            return 0
        case .medium:
            return 1910239232
        case .large:
            return 4312125440
        }
    }
    
    var fileSizeInGB: Double {
        switch self {
        case .small:
            return 0
        case .medium:
            return Double(fileSizeInBytes) / (1000 * 1000 * 1000)
        case .large:
            return Double(fileSizeInBytes) / (1000 * 1000 * 1000)
        }
    }
        
    
    
    var hasAvailableDiskSpace: Bool {
        let fileSizeInBytes = fileSizeInBytes
        let freeDiskSpace = FileManager.default.availableDiskSpaceInBytes
        return freeDiskSpace > fileSizeInBytes + 100 * 1024 * 1024 // 100MB buffer
    }
    
}

extension FileManager {
    var availableDiskSpaceInBytes: Int64 {
        let documentDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!

        do {
            let values = try documentDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            if let available = values.volumeAvailableCapacityForImportantUsage {
                return available
            }
        } catch {
            print("Error retrieving available disk space: \(error)")
        }
        return 0
    }
}


