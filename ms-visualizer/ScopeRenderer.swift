//
//  ScopeRenderer.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

/// Green oscilloscope waveform line on black, with glow effect.
struct ScopeRenderer: VisualizationRenderer {

    func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        data: VisualizationData,
        state: inout VisualizationAnimationState,
        timestamp: Date
    ) {
        let samples = data.waveformSamples
        guard samples.count > 1 else { return }

        let centerY = size.height * 0.5
        let amplitude = size.height * 0.38
        let sampleCount = samples.count

        // Build the waveform path
        var waveformPath = Path()
        for i in 0..<sampleCount {
            let x = CGFloat(i) / CGFloat(sampleCount - 1) * size.width
            let y = centerY - CGFloat(samples[i]) * amplitude

            if i == 0 {
                waveformPath.move(to: CGPoint(x: x, y: y))
            } else {
                waveformPath.addLine(to: CGPoint(x: x, y: y))
            }
        }

        // Draw glow (wider, more transparent green behind the line)
        let energy = CGFloat(data.overallEnergy)
        let glowWidth = 6.0 + energy * 8.0

        var glowContext = context
        glowContext.opacity = 0.3 + Double(energy) * 0.3
        glowContext.stroke(
            waveformPath,
            with: .color(Color(red: 0.0, green: 0.9, blue: 0.2)),
            lineWidth: glowWidth
        )

        // Draw main waveform line
        let lineWidth = 1.5 + energy * 2.0
        context.stroke(
            waveformPath,
            with: .color(Color(red: 0.1, green: 1.0, blue: 0.3)),
            lineWidth: lineWidth
        )

        // Draw center line (dim)
        var centerContext = context
        centerContext.opacity = 0.08
        let centerLine = Path { p in
            p.move(to: CGPoint(x: 0, y: centerY))
            p.addLine(to: CGPoint(x: size.width, y: centerY))
        }
        centerContext.stroke(centerLine, with: .color(.green), lineWidth: 0.5)

        // Draw subtle grid lines
        var gridContext = context
        gridContext.opacity = 0.04
        let gridSpacing = size.height / 8
        for j in 1..<8 {
            let gy = CGFloat(j) * gridSpacing
            let gridLine = Path { p in
                p.move(to: CGPoint(x: 0, y: gy))
                p.addLine(to: CGPoint(x: size.width, y: gy))
            }
            gridContext.stroke(gridLine, with: .color(.green), lineWidth: 0.5)
        }
    }
}
