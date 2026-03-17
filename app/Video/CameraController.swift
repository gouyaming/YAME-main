//
//  CameraController.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import AVFoundation
import CoreImage
import SwiftUI
import Vision

#if os(iOS)
    import UIKit
#endif

@Observable
public class CameraController: NSObject, @unchecked Sendable {
    private var framesContinuation: AsyncStream<CMSampleBuffer>.Continuation?

    public var backCamera = true {
        didSet {
            stop()
            start()
            // Validate and adjust preset after camera switch
            if isRunning {
                validateAndAdjustPreset()
            }
        }
    }

    // Torch (flashlight) control
    public var isTorchEnabled: Bool = false {
        didSet {
            toggleTorch(on: isTorchEnabled)
        }
    }

    // Toggle torch (flashlight) on/off
    private func toggleTorch(on: Bool) {
        guard let device = device, device.hasTorch, device.position == .back else { return }

        do {
            try device.lockForConfiguration()
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        } catch {
            print("Failed to toggle torch: \(error)")
        }
    }

    public var devices = [AVCaptureDevice]()

    public var device: AVCaptureDevice? = AVCaptureDevice.default(for: .video) {
        didSet {
            stop()
            start()
        }
    }

    public private(set) var permissionGranted = true
    public var authorizationStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    private var captureSession: AVCaptureSession?
    private let sessionQueue = DispatchQueue(label: "sessionQueue", qos: .userInteractive)
    @objc private dynamic var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?

    public func attach(continuation: AsyncStream<CMSampleBuffer>.Continuation) {
        sessionQueue.async {
            self.framesContinuation = continuation
        }
    }

    public func detatch() {
        sessionQueue.async {
            self.framesContinuation = nil
        }
    }

    public func stop() {
        sessionQueue.sync { [self] in        
            captureSession?.stopRunning()
            captureSession = nil
            resetFrameSimilarityDetection()
            markAnalysisCompleted()
        }
    }

    public func start() {
        sessionQueue.async { [self] in
            let captureSession = AVCaptureSession()
            self.captureSession = captureSession

            self.checkPermission()
            self.setupCaptureSession(position: backCamera ? .back : .front)
            captureSession.startRunning()
            
            // Validate and adjust preset after starting camera
            DispatchQueue.main.async {
                self.validateAndAdjustPreset()
            }
        }
    }

    public func startAsync() async {
        return await withCheckedContinuation { continuation in
            sessionQueue.async { [self] in
                let captureSession = AVCaptureSession()
                self.captureSession = captureSession

                self.checkPermission()
                self.setupCaptureSession(position: backCamera ? .back : .front)
                captureSession.startRunning()

                // Validate and adjust preset after starting camera
                DispatchQueue.main.async {
                    self.validateAndAdjustPreset()
                }

                continuation.resume()
            }
        }
    }

    #if os(iOS)
        private func setOrientation(_ orientation: UIDeviceOrientation) {
            guard let captureSession else { return }

            let angle: Double?
            switch orientation {
            case .unknown, .faceDown:
                angle = nil
            case .portrait, .faceUp:
                angle = 90
            case .portraitUpsideDown:
                angle = 270
            case .landscapeLeft:
                angle = 0
            case .landscapeRight:
                angle = 180
            @unknown default:
                angle = nil
            }

            if let angle {
                for output in captureSession.outputs {
                    output.connection(with: .video)?.videoRotationAngle = angle
                }
            }
        }

        private func updateRotation(rotation: CGFloat) {
            guard let captureSession else { return }
            for output in captureSession.outputs {
                output.connection(with: .video)?.videoRotationAngle = rotation
            }
        }
    #endif

    func checkPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            // The user has previously granted access to the camera.
            permissionGranted = true

        case .notDetermined:
            // The user has not yet been asked for camera access.
            requestPermission()

        // Combine the two other cases into the default case
        default:
            permissionGranted = false
        }
    }

    func requestPermission() {
        // Strong reference not a problem here but might become one in the future.
        AVCaptureDevice.requestAccess(for: .video) { [unowned self] granted in
            self.permissionGranted = granted
        }
    }

    let videoOutput = AVCaptureVideoDataOutput()

    func setupCaptureSession(position: AVCaptureDevice.Position) {
        guard let captureSession else { return }

        guard permissionGranted else {
            print("No permission for camera")
            return
        }

        let deviceTypes: [AVCaptureDevice.DeviceType]
        #if os(iOS)
            deviceTypes = [.builtInDualCamera, .builtInWideAngleCamera]
        #else
            deviceTypes = [.external, .continuityCamera, .builtInWideAngleCamera]
        #endif

        let videoDeviceDiscoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: deviceTypes,
            mediaType: .video,
            position: position)

        let videoDevice: AVCaptureDevice?
        if let device, videoDeviceDiscoverySession.devices.contains(device) {
            videoDevice = self.device
        } else {
            videoDevice = videoDeviceDiscoverySession.devices.first
        }

        if devices.isEmpty {
            devices = videoDeviceDiscoverySession.devices
        }

        guard
            let videoDevice
        else {
            print("Unable to find video device")
            return
        }
        guard let videoDeviceInput = try? AVCaptureDeviceInput(device: videoDevice) else {
            print("Unable to create AVCaptureDeviceInput")
            return
        }
        guard captureSession.canAddInput(videoDeviceInput) else {
            print("Unable to add input")
            return
        }
        captureSession.addInput(videoDeviceInput)

        captureSession.addOutput(videoOutput)
        captureSession.sessionPreset = settings.cameraPreset.avPreset
        print("Camera preset set to: \(settings.cameraPreset.rawValue)")

        #if os(iOS)
            updateRotation(rotation: 90)
        #endif
    }

    public func setSampleBufferDelegate() {
        guard permissionGranted else { return }
        videoOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "sampleBufferQueue"))
        withAnimation {
            self.isRunning = true
        }
    }

    public var isRunning: Bool = false {
        didSet {
            if !isRunning {
                // Reset frame similarity detection when stopping
                resetFrameSimilarityDetection()
                markAnalysisCompleted()
            }
        }
    }

    override public init() {
        super.init()
        similarityThreshold = Float(settings.similarityThreshold)
        #if os(iOS)
            NotificationCenter.default.addObserver(self, selector: #selector(handleDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        #endif
    }

    deinit {
        #if os(iOS)
            NotificationCenter.default.removeObserver(self, name: UIApplication.didEnterBackgroundNotification, object: nil)
        #endif
    }

    #if os(iOS)
        @objc private func handleDidEnterBackground() {
            if isRunning {
                isRunning = false
            }
        }
    #endif

    // Frame similarity detection
    public var actualSimilarity: Float = 0.0 // Actual similarity value (0.0 to 1.0)
    private var lastFrameFeatureprint: VNFeaturePrintObservation?
    public private(set) var similarityThreshold: Float = 0.9 // Similarity threshold (0.0 to 1.0)

    // Public method to adjust similarity threshold
    public func setSimilarityThreshold(_ threshold: Float) {
        let clampedThreshold = min(max(threshold, 0.0), 1.0)
        // Update the threshold (since it's currently private, we could make it public if needed)
        // For now, we'll keep the current implementation
        similarityThreshold = clampedThreshold
    }
    
    
    private let settings = Settings()
    
    class Settings {
        @AppStorage("isFrameSimilarityDetectionEnabled") var isFrameSimilarityDetectionEnabled: Bool = true
        @AppStorage("similarityThreshold") var similarityThreshold: Double = 0.9
        @AppStorage("cameraPreset") var cameraPreset: CameraPreset = .hd720p
    }
    
    // Public method to update camera preset
    public func setCameraPreset(_ preset: CameraPreset) {
        sessionQueue.async { [weak self] in
            guard let self = self, let captureSession = self.captureSession else { return }
            
            captureSession.beginConfiguration()
            if captureSession.canSetSessionPreset(preset.avPreset) {
                captureSession.sessionPreset = preset.avPreset
                print("Camera preset set to: \(preset.rawValue)")
            } else {
                print("Cannot set camera preset: \(preset.rawValue)")
            }
            captureSession.commitConfiguration()
        }
    }
    
    // Get supported camera presets for current camera position
    public func getSupportedPresets() -> [CameraPreset] {
        guard let captureSession = captureSession, permissionGranted else {
            // If no session or no permission, return default supported presets
            return [.low, .medium, .high, .hd720p]
        }
        
        return CameraPreset.allCases.filter { captureSession.canSetSessionPreset($0.avPreset) }
    }
    
    // Get the best fallback preset from supported presets
    public func getBestFallbackPreset(from supportedPresets: [CameraPreset]) -> CameraPreset {
        // Use the ordered fallback priority to find the best supported preset
        for preset in CameraPreset.orderedByFallbackPriority {
            if supportedPresets.contains(preset) {
                return preset
            }
        }
        
        // Fallback to the first supported preset if none from preferred order is found
        return supportedPresets.first ?? .low
    }
    
    // Check if current preset is supported and downgrade if necessary
    public func validateAndAdjustPreset() {
        let supportedPresets = getSupportedPresets()
        let currentPreset = settings.cameraPreset
        
        if !supportedPresets.contains(currentPreset) {
            let fallbackPreset = getBestFallbackPreset(from: supportedPresets)
            print("Current preset \(currentPreset.rawValue) not supported, downgrading to \(fallbackPreset.rawValue)")
            
            // Update settings
            DispatchQueue.main.async {
                self.settings.cameraPreset = fallbackPreset
            }
            
            // Apply the new preset
            setCameraPreset(fallbackPreset)
        }
    }
    
    // Switch to next supported preset
    public func switchToNextPreset() {
        let supportedPresets = getSupportedPresets()
        guard supportedPresets.count > 1 else { return }
        
        let currentPreset = settings.cameraPreset
        
        // Find current preset index in supported presets
        if let currentIndex = supportedPresets.firstIndex(of: currentPreset) {
            let nextIndex = (currentIndex + 1) % supportedPresets.count
            let nextPreset = supportedPresets[nextIndex]
            
            // Update settings
            DispatchQueue.main.async {
                self.settings.cameraPreset = nextPreset
            }
            
            // Apply the new preset
            setCameraPreset(nextPreset)
            
            print("Switched preset from \(currentPreset.rawValue) to \(nextPreset.rawValue)")
        }
    }
    
    private var isFrameSimilarityDetectionEnabled: Bool {
        settings.isFrameSimilarityDetectionEnabled
    }

    // Frame significance change detection states
    private var lastSignificantChange: Bool?
    private var forcedAnalysisRequested: Bool = false
    private var analysisCompleted: Bool = false

    // Reset forced analysis state
    public func resetForcedAnalysisState() {
        forcedAnalysisRequested = false
        analysisCompleted = false
        lastSignificantChange = nil
    }

    // Check if forced analysis is needed based on state change
    public var needsForcedAnalysis: Bool {
        return forcedAnalysisRequested && !analysisCompleted
    }

    // Mark that analysis has been completed
    public func markAnalysisCompleted() {
        analysisCompleted = true
        forcedAnalysisRequested = false
    }

    // Detect state change from false to true
    private func detectSignificanceStateChange(_ current: Bool) -> Bool {
        defer { lastSignificantChange = current }

        guard let last = lastSignificantChange else {
            return true
        }

        // Detect transition from false to true
        if !last && current {
            forcedAnalysisRequested = true
            analysisCompleted = false
            return true
        }

        // if current is true, we always return true to indicate a state change.
        return needsForcedAnalysis || current
    }
}

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    public func captureOutput(
        _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard isRunning else {
            return
        }

        guard sampleBuffer.isValid && sampleBuffer.imageBuffer != nil else {
            return
        }

        // Check frame similarity if enabled
        if isFrameSimilarityDetectionEnabled {
            checkFrameSimilarity(sampleBuffer: sampleBuffer) { [weak self] isSignificantChange in
                guard let self = self else { return }

                // Detect state change from false to true
                let stateChanged = self.detectSignificanceStateChange(isSignificantChange)

                // Always yield the frame, but mark its significance and state change
                self.framesContinuation?.yield(sampleBuffer.withSignificanceMarker(stateChanged))
            }
        } else {
            framesContinuation?.yield(sampleBuffer)
        }
    }

    // MARK: - Frame Similarity Detection

    private func checkFrameSimilarity(sampleBuffer: CMSampleBuffer, completion: @escaping (Bool) -> Void) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            completion(true)
            return
        }

        let request = VNGenerateImageFeaturePrintRequest { [weak self] request, error in
            guard let self = self else {
                completion(true)
                return
            }

            if let error = error {
                print("Feature print generation error: \(error)")
                completion(true)
                return
            }

            guard let featureprint = request.results?.first as? VNFeaturePrintObservation else {
                completion(true)
                return
            }

            // Compare with last frame if available
            if let lastFeatureprint = self.lastFrameFeatureprint {
                do {
                    var similarity: Float = 0.0
                    try featureprint.computeDistance(&similarity, to: lastFeatureprint)

                    // Distance is inversely related to similarity
                    // If distance is low (similarity is high), skip the frame
                    self.actualSimilarity = 1.0 - similarity
                    let isSignificantChange = self.actualSimilarity < self.similarityThreshold

//                    print("Frame similarity: \(String(format: "%.3f", actualSimilarity)), threshold: \(self.similarityThreshold), processing: \(isSignificantChange)")

                    // Update last frame feature print
                    self.lastFrameFeatureprint = featureprint

                    DispatchQueue.main.async {
                        completion(isSignificantChange)
                    }
                } catch {
                    print("Similarity computation error: \(error)")
                    self.lastFrameFeatureprint = featureprint
                    DispatchQueue.main.async {
                        completion(true)
                    }
                }
            } else {
                // First frame, always process
                self.lastFrameFeatureprint = featureprint
                DispatchQueue.main.async {
                    completion(true)
                }
            }
        }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
            } catch {
                print("Vision request error: \(error)")
                DispatchQueue.main.async {
                    completion(true)
                }
            }
        }
    }

    // Reset frame similarity detection state
    public func resetFrameSimilarityDetection() {
        lastFrameFeatureprint = nil
    }
}
