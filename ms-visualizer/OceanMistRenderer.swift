//
//  OceanMistRenderer.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

/// Soft blue/teal frequency bars with glow effect on a dark ocean-blue background.
struct OceanMistRenderer: VisualizationRenderer {

    func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        data: VisualizationData,
        state: inout VisualizationAnimationState,
        timestamp: Date
    ) {
        let barCount = data.barLevels.count
        guard barCount > 0 else { return }

        let gap: CGFloat = 4
        let barWidth = (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount)
        let baselineY = size.height * 0.78
        let maxBarHeight = size.height * 0.72

        // Draw glow layer behind bars
        var glowContext = context
        glowContext.opacity = 0.3
        for i in 0..<barCount {
            let level = CGFloat(data.barLevels[i])
            let x = CGFloat(i) * (barWidth + gap)
            let barHeight = level * maxBarHeight
            let barY = baselineY - barHeight

            if barHeight > 1 {
                let glowRect = CGRect(
                    x: x - 3, y: barY - 3,
                    width: barWidth + 6, height: barHeight + 6
                )
                glowContext.fill(
                    Path(roundedRect: glowRect, cornerRadius: 4),
                    with: .color(Color(red: 0.0, green: 0.6, blue: 0.9).opacity(0.5))
                )
            }
        }

        // Draw bars
        for i in 0..<barCount {
            let level = CGFloat(data.barLevels[i])
            let peakLevel = CGFloat(data.peakLevels[i])

            let x = CGFloat(i) * (barWidth + gap)
            let barHeight = level * maxBarHeight
            let barY = baselineY - barHeight

            if barHeight > 0.5 {
                let barRect = CGRect(x: x, y: barY, width: barWidth, height: barHeight)
                let gradient = Gradient(stops: [
                    .init(color: Color(red: 0.0, green: 0.9, blue: 1.0), location: 0.0),
                    .init(color: Color(red: 0.0, green: 0.5, blue: 0.85), location: 0.5),
                    .init(color: Color(red: 0.0, green: 0.3, blue: 0.6), location: 1.0)
                ])
                context.fill(
                    Path(roundedRect: barRect, cornerRadius: 3),
                    with: .linearGradient(
                        gradient,
                        startPoint: CGPoint(x: x, y: barY),
                        endPoint: CGPoint(x: x, y: baselineY)
                    )
                )
            }

            // Peak indicator - light cyan
            if peakLevel > 0.01 {
                let peakY = baselineY - peakLevel * maxBarHeight
                let peakRect = CGRect(x: x, y: peakY - 2, width: barWidth, height: 2)
                context.fill(
                    Path(roundedRect: peakRect, cornerRadius: 1),
                    with: .color(Color(red: 0.6, green: 0.95, blue: 1.0).opacity(0.85))
                )
            }

            // Reflection - blue tinted
            if barHeight > 0.5 {
                let reflectionHeight = barHeight * 0.2
                let reflectionRect = CGRect(x: x, y: baselineY + 2, width: barWidth, height: reflectionHeight)

                var reflectionContext = context
                reflectionContext.opacity = 0.08
                reflectionContext.fill(
                    Path(roundedRect: reflectionRect, cornerRadius: 3),
                    with: .color(Color(red: 0.0, green: 0.5, blue: 0.8))
                )
            }
        }

        // Baseline
        var baselineContext = context
        baselineContext.opacity = 0.1
        let baselinePath = Path { p in
            p.move(to: CGPoint(x: 0, y: baselineY + 1))
            p.addLine(to: CGPoint(x: size.width, y: baselineY + 1))
        }
        baselineContext.stroke(baselinePath, with: .color(Color(red: 0.3, green: 0.7, blue: 1.0)), lineWidth: 0.5)
    }
}
