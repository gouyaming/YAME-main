//
//  CameraPreset.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/30.
//

import AVFoundation
import Foundation
import SwiftUI

public enum CameraPreset: String, CaseIterable, Codable, Hashable, Identifiable {
    public var id: String {
        rawValue
    }
    
    case low = "low"
    case medium = "medium"
    case high = "high"
    case hd720p = "hd720p"
    case hd1080p = "hd1080p"
    case hd4K3840x2160 = "hd4K3840x2160"
    
    public var description: LocalizedStringKey {
        switch self {
        case .low:
            return "Low (352x288)"
        case .medium:
            return "Medium (480x360)"
        case .high:
            return "High (640x480)"
        case .hd720p:
            return "HD 720p (1280x720)"
        case .hd1080p:
            return "HD 1080p (1920x1080)"
        case .hd4K3840x2160:
            return "4K (3840x2160)"
        }
    }
    
    public var avPreset: AVCaptureSession.Preset {
        switch self {
        case .low:
            return .low
        case .medium:
            return .medium
        case .high:
            return .high
        case .hd720p:
            return .hd1280x720
        case .hd1080p:
            return .hd1920x1080
        case .hd4K3840x2160:
            return .hd4K3840x2160
        }
    }
    
    // Compact display name for toolbar button
    public var compactName: LocalizedStringKey {
        switch self {
        case .low:
            return "Low"
        case .medium:
            return "Med"
        case .high:
            return "High"
        case .hd720p:
            return "720p"
        case .hd1080p:
            return "1080p"
        case .hd4K3840x2160:
            return "4K"
        }
    }
    
    // Performance impact indicator
    public var performanceLevel: LocalizedStringKey {
        switch self {
        case .low, .medium:
            return "Low impact"
        case .high, .hd720p:
            return "Medium impact"
        case .hd1080p:
            return "High impact"
        case .hd4K3840x2160:
            return "Very high impact"
        }
    }
    
    // Priority order for fallback (higher number = higher priority)
    public var fallbackPriority: Int {
        switch self {
        case .low:
            return 1
        case .medium:
            return 2
        case .high:
            return 3
        case .hd720p:
            return 4
        case .hd1080p:
            return 5
        case .hd4K3840x2160:
            return 6
        }
    }
    
    // Check if this preset is commonly supported by front cameras
    public var isFrontCameraFriendly: Bool {
        switch self {
        case .low, .medium, .high:
            return true
        case .hd720p:
            return true  // Most front cameras support 720p
        case .hd1080p, .hd4K3840x2160:
            return false // Higher resolutions often not supported by front cameras
        }
    }
}

extension CameraPreset {
    // Get ordered fallback presets
    public static var orderedByFallbackPriority: [CameraPreset] {
        return CameraPreset.allCases.sorted { $0.fallbackPriority > $1.fallbackPriority }
    }
}
