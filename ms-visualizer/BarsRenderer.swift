//
//  BarsRenderer.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

/// Classic Windows Media Player frequency bars: green→yellow→red gradient with white peaks and reflections.
struct BarsRenderer: VisualizationRenderer {

    func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        data: VisualizationData,
        state: inout VisualizationAnimationState,
        timestamp: Date
    ) {
        let barCount = data.barLevels.count
        guard barCount > 0 else { return }

        let gap: CGFloat = 3
        let barWidth = (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount)
        let baselineY = size.height * 0.78
        let maxBarHeight = size.height * 0.72

        for i in 0..<barCount {
            let level = CGFloat(data.barLevels[i])
            let peakLevel = CGFloat(data.peakLevels[i])

            let x = CGFloat(i) * (barWidth + gap)
            let barHeight = level * maxBarHeight
            let barY = baselineY - barHeight

            // Bar with WMP gradient (green bottom, yellow middle, red top)
            if barHeight > 0.5 {
                let barRect = CGRect(x: x, y: barY, width: barWidth, height: barHeight)
                let gradient = Gradient(stops: [
                    .init(color: Color(red: 1.0, green: 0.1, blue: 0.1), location: 0.0),
                    .init(color: Color(red: 1.0, green: 0.85, blue: 0.0), location: 0.4),
                    .init(color: Color(red: 0.0, green: 0.9, blue: 0.1), location: 1.0)
                ])
                context.fill(
                    Path(roundedRect: barRect, cornerRadius: 1.5),
                    with: .linearGradient(
                        gradient,
                        startPoint: CGPoint(x: x, y: barY),
                        endPoint: CGPoint(x: x, y: baselineY)
                    )
                )
            }

            // Peak indicator
            if peakLevel > 0.01 {
                let peakY = baselineY - peakLevel * maxBarHeight
                let peakRect = CGRect(x: x, y: peakY - 2, width: barWidth, height: 2)
                context.fill(
                    Path(peakRect),
                    with: .color(.white.opacity(0.9))
                )
            }

            // Reflection below baseline
            if barHeight > 0.5 {
                let reflectionHeight = barHeight * 0.25
                let reflectionRect = CGRect(x: x, y: baselineY + 2, width: barWidth, height: reflectionHeight)

                var reflectionContext = context
                reflectionContext.opacity = 0.12
                let reflectionGradient = Gradient(stops: [
                    .init(color: Color(red: 0.0, green: 0.9, blue: 0.1), location: 0.0),
                    .init(color: Color(red: 0.0, green: 0.3, blue: 0.0), location: 1.0)
                ])
                reflectionContext.fill(
                    Path(roundedRect: reflectionRect, cornerRadius: 1.5),
                    with: .linearGradient(
                        reflectionGradient,
                        startPoint: CGPoint(x: x, y: baselineY + 2),
                        endPoint: CGPoint(x: x, y: baselineY + 2 + reflectionHeight)
                    )
                )
            }
        }

        // Subtle baseline separator
        var baselineContext = context
        baselineContext.opacity = 0.15
        let baselinePath = Path { p in
            p.move(to: CGPoint(x: 0, y: baselineY + 1))
            p.addLine(to: CGPoint(x: size.width, y: baselineY + 1))
        }
        baselineContext.stroke(baselinePath, with: .color(.white), lineWidth: 0.5)
    }
}
