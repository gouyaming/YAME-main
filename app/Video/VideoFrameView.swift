//
//  VideoFrameView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/14.
//

import AVFoundation
import CoreImage
import Foundation
import SwiftUI

/// Displays a stream of video frames
public struct VideoFrameView: View {

    public let frames: AsyncStream<CVImageBuffer>
    public let cameraType: CameraType
    public let action: ((CVImageBuffer) -> Void)?
    public let isBackCamera: Bool
    public let currentPreset: CameraPreset

    @State private var hold: Bool = false
    @State private var videoFrame: CVImageBuffer?
    @State private var isCameraSwitching: Bool = false
    @State private var isPresetSwitching: Bool = false
    @State private var lastCameraState: Bool?
    @State private var lastPreset: CameraPreset?
    @State private var flipDirection: CGFloat = 1 // 1 for normal, -1 for flipped

    private var backgroundColor: Color {
        .black
    }

    public init(
        frames: AsyncStream<CVImageBuffer>,
        cameraType: CameraType,
        isBackCamera: Bool,
        currentPreset: CameraPreset,
        action: ((CVImageBuffer) -> Void)?
    ) {
        self.frames = frames
        self.cameraType = cameraType
        
        self.isBackCamera = isBackCamera
        self.currentPreset = currentPreset
        self.action = action
    }

    public var body: some View {
        VStack {
            if let videoFrame {
                _ImageView(image: videoFrame)
                    .scaleEffect(x: flipDirection, y: 1)
                    .blur(radius: isCameraSwitching ? 5 : (isPresetSwitching ? 8 : 0))
                    .brightness((isCameraSwitching || isPresetSwitching) ? -0.1 : 0)
                    .animation(.easeInOut(duration: 0.2), value: isCameraSwitching)
                    .animation(.easeInOut(duration: 0.4), value: isPresetSwitching)
                    .animation(.easeInOut(duration: 0.2), value: flipDirection)
            } else {
                ProgressView()
                    .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backgroundColor)
        .clipShape(Rectangle())
        .overlay {
            // Add corner borders to the VideoFrameView
            CornerBorder(color: .white, lineWidth: 1, cornerLength: 20)
        }
        .onTapGesture {
            tap()
        }
        .task {
            // feed frames to the _ImageView
            if Task.isCancelled {
                return
            }
            for await frame in frames {
                if !hold {
                    videoFrame = frame
                }
            }
        }
        .onChange(of: cameraType) { _, newType in
            // No matter what, when the user switches to .continuous,
            // we need to continue showing updated frames
            if newType == .continuous {
                hold = false
            }
        }
        .onChange(of: isBackCamera) { _, newValue in
            // Only animate if this is not the first time (avoid animation on initial load)
            if let lastState = lastCameraState, lastState != newValue {
                performCameraSwitchAnimation()
            }
            lastCameraState = newValue
        }
        .onChange(of: currentPreset) { _, newValue in
            // Only animate if this is not the first time (avoid animation on initial load)
            if let lastPresetValue = lastPreset, lastPresetValue != newValue {
                performPresetSwitchAnimation()
            }
            lastPreset = newValue
        }
        .onAppear {
            lastCameraState = isBackCamera
            lastPreset = currentPreset
            // Set initial flip direction based on camera type
            flipDirection = isBackCamera ? 1 : -1
        }
    }

    private func tap() {
        if hold {
            // resume
            hold = false
        } else if let videoFrame {
            hold = true
            if let action {
                action(videoFrame)
            }
        }
    }
    
    private func performCameraSwitchAnimation() {
        // Start animation with blur effect
        withAnimation(.easeInOut(duration: 0.15)) {
            isCameraSwitching = true
        }
        
        // Perform the flip in the middle of the animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.075) {
            withAnimation(.easeInOut(duration: 0.15)) {
                flipDirection = isBackCamera ? 1 : -1
            }
        }
        
        // End blur animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeOut(duration: 0.2)) {
                isCameraSwitching = false
            }
        }
    }
    
    private func performPresetSwitchAnimation() {
        // Start animation with blur effect (much slower than camera switch)
        withAnimation(.easeInOut(duration: 0.4)) {
            isPresetSwitching = true
        }
        
        // End blur animation after a much longer delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.6)) {
                isPresetSwitching = false
            }
        }
    }
}

/// A view that draws border lines at the four corners of its container
private struct CornerBorder: View {
    let color: Color
    let lineWidth: CGFloat
    let cornerLength: CGFloat

    // Common stroke style to ensure consistent rendering
    private var strokeStyle: StrokeStyle {
        StrokeStyle(
            lineWidth: lineWidth,
            lineCap: .square,
            lineJoin: .miter
        )
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height

            // Adjusted positions to account for line width
            let adjustedLineWidth = lineWidth / 2
            let x0 = adjustedLineWidth
            let y0 = adjustedLineWidth
            let xMax = width - adjustedLineWidth
            let yMax = height - adjustedLineWidth

            ZStack {
                // Top Left Corner
                CornerShape(
                    start: CGPoint(x: x0, y: cornerLength),
                    corner: CGPoint(x: x0, y: y0),
                    end: CGPoint(x: cornerLength, y: y0)
                )
                .stroke(color, style: strokeStyle)

                // Top Right Corner
                CornerShape(
                    start: CGPoint(x: width - cornerLength, y: y0),
                    corner: CGPoint(x: xMax, y: y0),
                    end: CGPoint(x: xMax, y: cornerLength)
                )
                .stroke(color, style: strokeStyle)

                // Bottom Left Corner
                CornerShape(
                    start: CGPoint(x: x0, y: height - cornerLength),
                    corner: CGPoint(x: x0, y: yMax),
                    end: CGPoint(x: cornerLength, y: yMax)
                )
                .stroke(color, style: strokeStyle)

                // Bottom Right Corner
                CornerShape(
                    start: CGPoint(x: width - cornerLength, y: yMax),
                    corner: CGPoint(x: xMax, y: yMax),
                    end: CGPoint(x: xMax, y: height - cornerLength)
                )
                .stroke(color, style: strokeStyle)
            }
        }
    }
}

/// A shape that represents a single corner with two line segments
private struct CornerShape: Shape {
    let start: CGPoint
    let corner: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: start)
        path.addLine(to: corner)
        path.addLine(to: end)
        return path
    }
}

#if os(iOS)
    /// Internal view to display a CVImageBuffer
    private struct _ImageView: UIViewRepresentable {
        let image: Any
        var gravity = CALayerContentsGravity.resizeAspectFill

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.layer.contentsGravity = gravity
            return view
        }

        func updateUIView(_ uiView: UIView, context: Context) {
            uiView.layer.contents = image
        }
    }
#else
    private struct _ImageView: NSViewRepresentable {
        let image: Any
        var gravity = CALayerContentsGravity.resizeAspectFill

        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            view.wantsLayer = true
            view.layer?.contentsGravity = gravity
            return view
        }

        func updateNSView(_ uiView: NSView, context: Context) {
            uiView.layer?.contents = image
        }
    }

#endif
