//
//  OCRProcessor.swift
//  YAME
//
//  Created by AI Assistant on 2025/7/8.
//

import Foundation
import Vision
import CoreImage
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

class OCRProcessor: ObservableObject {
    
    static let shared = OCRProcessor()
    
    @Published var isProcessing = false
    @Published var lastRecognizedText = ""
    
    private init() {}
    
    /// Perform OCR on a given image buffer
    /// - Parameter imageBuffer: The image buffer to process
    /// - Returns: Recognized text from the image
    func recognizeText(from imageBuffer: CVImageBuffer) async -> String {
        await MainActor.run {
            isProcessing = true
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
            }
        }
        
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        guard let cgImage = CIContext().createCGImage(ciImage, from: ciImage.extent) else {
            return ""
        }
        
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                guard error == nil else {
                    continuation.resume(returning: "")
                    return
                }
                
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let recognizedText = observations.toLines(imageSize: .init(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
                
                continuation.resume(returning: recognizedText)
            }
            
            // Configure OCR request
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: "")
            }
        }
    }
    
    /// Format OCR text to be included in the prompt
    /// - Parameter text: The recognized text
    /// - Returns: Formatted text for prompt inclusion
    func formatTextForPrompt(_ text: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return ""
        }
        return """
        \(ocrPrompt)
        --------
        \(text)
        """
    }

    var ocrPrompt: String {
        "You are an expert in image text understanding. Given OCR results below, reconstruct the original paragraph in top-to-bottom order. If some words are missing or unclear, complete them reasonably to make the text fluent and coherent.".localized()
    }
}


struct OCRLine {
    let text: String
    let boundingBox: CGRect  // 实际像素坐标
}


extension Array where Element == VNRecognizedTextObservation {
    
    func toSortedOCRLines(imageSize: CGSize) -> [OCRLine] {
        let lines: [OCRLine] = self.compactMap { obs in
            guard let topText = obs.topCandidates(1).first else { return nil }
            let rect = VNImageRectForNormalizedRect(obs.boundingBox,
                                                    Int(imageSize.width),
                                                    Int(imageSize.height))
            return OCRLine(text: topText.string, boundingBox: rect)
        }
        return lines.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
    }

    
    func toLines(imageSize: CGSize) -> String {
        let lines = self.toSortedOCRLines(imageSize: imageSize)
        return lines.map { $0.text }.joined(separator: "\n")
    }

}

