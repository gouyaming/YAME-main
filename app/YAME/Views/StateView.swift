//
//  StateView.swift
//  YAME
//
//  Created by Gougouyaming on 2025/5/16.
//

import SwiftUI

struct StateView: View {
    let taskState: VisionTaskState

    @Namespace private var animationNamespace

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if taskState == .loading || taskState == .seeing {
                    ProgressView()
                        .tint(taskState.foregroundColor)
                        .controlSize(.small)
                        .transition(.opacity.combined(with: .scale))
                        .matchedGeometryEffect(id: "icon", in: animationNamespace)
                } else if !taskState.symbolName.isEmpty {
                    Image(systemName: taskState.symbolName)
                        .font(.caption)
                        .transition(.opacity.combined(with: .scale))
                        .matchedGeometryEffect(id: "icon", in: animationNamespace)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: taskState)
            Text(taskState.rawValue.capitalized.localized())
                .fixedSize()  // Ensure width updates immediately with content
                .transition(.opacity)
                .matchedGeometryEffect(id: "text", in: animationNamespace)
                .animation(.easeInOut(duration: 0.25), value: taskState)
        }
        .frame(minWidth: 60)
        .padding(.vertical, 6.0)
        .padding(.horizontal, 10.0)
        .background {
            #if os(iOS)
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay {
                        Capsule()
                            .fill(taskState.backgroundColor)
                            .blendMode(.plusLighter)
                    }
                    .environment(\.colorScheme, .dark)
            #else
                Capsule()
                    .fill(taskState.backgroundColor)
            #endif
        }
        .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
        .foregroundStyle(taskState.foregroundColor)
        .font(.caption.weight(.semibold))
        .animation(.easeInOut(duration: 0.25), value: taskState)
        .layoutPriority(1)
        .id(taskState)  // Ensure view identity for transition
    }
}
