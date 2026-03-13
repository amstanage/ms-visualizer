//
//  BatteryRenderer.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

/// Central glowing sphere with radiating frequency-driven spikes that slowly rotate.
struct BatteryRenderer: VisualizationRenderer {

    private let spikeCount = 32

    func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        data: VisualizationData,
        state: inout VisualizationAnimationState,
        timestamp: Date
    ) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let energy = CGFloat(data.overallEnergy)

        // Update rotation phase
        let dt = deltaTime(state: &state, timestamp: timestamp)
        state.pulsePhase += dt * (0.15 + Double(energy) * 0.3)

        let maxSpikeLength = min(size.width, size.height) * 0.38
        let coreRadius: CGFloat = 12 + energy * 18

        // Draw outer glow
        let outerGlowRadius = coreRadius + 40 + energy * 30
        let outerGlow = Path(ellipseIn: CGRect(
            x: center.x - outerGlowRadius,
            y: center.y - outerGlowRadius,
            width: outerGlowRadius * 2,
            height: outerGlowRadius * 2
        ))
        var outerContext = context
        outerContext.opacity = 0.08 + Double(energy) * 0.12
        outerContext.fill(
            outerGlow,
            with: .radialGradient(
                Gradient(colors: [
                    Color(red: 0.3, green: 0.7, blue: 1.0),
                    Color(red: 0.1, green: 0.3, blue: 0.6).opacity(0),
                ]),
                center: center,
                startRadius: coreRadius,
                endRadius: outerGlowRadius
            )
        )

        // Draw spikes
        let barCount = data.barLevels.count
        for i in 0..<spikeCount {
            let angle = (Double(i) / Double(spikeCount)) * .pi * 2 + state.pulsePhase

            // Map spike index to bar data
            let barIndex = i * barCount / spikeCount
            let level = CGFloat(barIndex < barCount ? data.barLevels[barIndex] : 0)
            let spikeLength = coreRadius + level * maxSpikeLength

            let innerX = center.x + cos(angle) * coreRadius * 0.8
            let innerY = center.y + sin(angle) * coreRadius * 0.8
            let outerX = center.x + cos(angle) * spikeLength
            let outerY = center.y + sin(angle) * spikeLength

            let spikePath = Path { p in
                p.move(to: CGPoint(x: innerX, y: innerY))
                p.addLine(to: CGPoint(x: outerX, y: outerY))
            }

            // Color shifts from cyan to white based on level
            let r = 0.3 + Double(level) * 0.7
            let g = 0.7 + Double(level) * 0.3
            let b = 1.0
            let spikeColor = Color(red: r, green: g, blue: b)
            let lineWidth = 1.5 + level * 2.5

            context.stroke(
                spikePath,
                with: .color(spikeColor.opacity(0.6 + Double(level) * 0.4)),
                lineWidth: lineWidth
            )

            // Spike glow
            var spikeGlowCtx = context
            spikeGlowCtx.opacity = Double(level) * 0.3
            spikeGlowCtx.stroke(
                spikePath,
                with: .color(Color(red: 0.4, green: 0.8, blue: 1.0)),
                lineWidth: lineWidth + 4
            )
        }

        // Draw core sphere
        let coreGlow = Path(ellipseIn: CGRect(
            x: center.x - coreRadius,
            y: center.y - coreRadius,
            width: coreRadius * 2,
            height: coreRadius * 2
        ))
        context.fill(
            coreGlow,
            with: .radialGradient(
                Gradient(colors: [
                    .white,
                    Color(red: 0.5, green: 0.85, blue: 1.0),
                    Color(red: 0.2, green: 0.5, blue: 0.9).opacity(0.3),
                ]),
                center: center,
                startRadius: 0,
                endRadius: coreRadius
            )
        )
    }

    private func deltaTime(state: inout VisualizationAnimationState, timestamp: Date) -> Double {
        let dt: Double
        if let last = state.lastTimestamp {
            dt = min(timestamp.timeIntervalSince(last), 0.1)
        } else {
            dt = 1.0 / 60.0
        }
        state.lastTimestamp = timestamp
        return dt
    }
}
