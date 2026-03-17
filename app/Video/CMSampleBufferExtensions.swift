//
//  CMSampleBufferExtensions.swift
//  Video
//
//  Created by Gougouyaming on 2025/5/30.
//

import CoreMedia

// MARK: - CMSampleBuffer Extension for Frame Significance
public extension CMSampleBuffer {
    private static let significantChangeKey = "YAMEFrameSignificantChange"
    
    // Add significance marker to sample buffer
    func withSignificanceMarker(_ isSignificant: Bool) -> CMSampleBuffer {
        // Attach significance information directly to the sample buffer
        let significanceValue = isSignificant ? kCFBooleanTrue : kCFBooleanFalse
        CMSetAttachment(self, key: CMSampleBuffer.significantChangeKey as CFString, value: significanceValue, attachmentMode: kCMAttachmentMode_ShouldPropagate)
        
        return self
    }
    
    // Get significance marker from sample buffer
    var isSignificantChange: Bool {
        guard let attachment = CMGetAttachment(self, key: CMSampleBuffer.significantChangeKey as CFString, attachmentModeOut: nil) else {
            return true // Default to significant if no marker
        }
        if let attachment = attachment as? Bool {
            return attachment
        }
        return true // Default to significant if attachment is not a boolean
    }

}
