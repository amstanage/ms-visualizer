//
//  AlchemyRenderer.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

/// Drifting particles that pulse with bass/mid/treble, color-shifting ambient visualization.
struct AlchemyRenderer: VisualizationRenderer {

    private let particleCount = 25

    func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        data: VisualizationData,
        state: inout VisualizationAnimationState,
        timestamp: Date
    ) {
        let dt = deltaTime(state: &state, timestamp: timestamp)

        // Initialize particles on first frame
        if !state.isInitialized || state.particles.count != particleCount {
            initializeParticles(state: &state, size: size)
            state.isInitialized = true
        }

        // Compute band energies (bass, mid, treble)
        let barCount = data.barLevels.count
        let third = barCount / 3
        let bassEnergy = averageEnergy(data.barLevels, from: 0, to: third)
        let midEnergy = averageEnergy(data.barLevels, from: third, to: third * 2)
        let trebleEnergy = averageEnergy(data.barLevels, from: third * 2, to: barCount)

        let bandEnergies: [Float] = [bassEnergy, midEnergy, trebleEnergy]

        // Advance color phase
        state.colorPhase += dt * 0.08

        // Update and draw each particle
        for i in 0..<state.particles.count {
            var p = state.particles[i]
            let band = p.frequencyBand
            let energy = CGFloat(bandEnergies[band])

            // Update velocity with slight drift and energy influence
            p.vx += (Double.random(in: -0.3...0.3)) * dt * 60
            p.vy += (Double.random(in: -0.3...0.3)) * dt * 60

            // Dampen velocity
            p.vx *= 0.98
            p.vy *= 0.98

            // Move
            p.x += p.vx * dt * 60
            p.y += p.vy * dt * 60

            // Wrap around edges
            if p.x < -30 { p.x = size.width + 30 }
            if p.x > size.width + 30 { p.x = -30 }
            if p.y < -30 { p.y = size.height + 30 }
            if p.y > size.height + 30 { p.y = -30 }

            // Pulse radius with energy
            p.radius = p.baseRadius * (1.0 + Double(energy) * 3.0)

            // Shift hue over time
            p.hue = (p.hue + dt * 0.02).truncatingRemainder(dividingBy: 1.0)

            state.particles[i] = p

            // Draw particle glow
            let hue = (p.hue + state.colorPhase).truncatingRemainder(dividingBy: 1.0)
            let particleColor = Color(hue: hue, saturation: 0.7 + Double(energy) * 0.3, brightness: 0.6 + Double(energy) * 0.4)

            let glowRadius = p.radius * 3
            let glowRect = CGRect(
                x: p.x - glowRadius, y: p.y - glowRadius,
                width: glowRadius * 2, height: glowRadius * 2
            )

            var glowCtx = context
            glowCtx.opacity = 0.15 + Double(energy) * 0.25
            glowCtx.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(colors: [
                        particleColor,
                        particleColor.opacity(0)
                    ]),
                    center: CGPoint(x: p.x, y: p.y),
                    startRadius: 0,
                    endRadius: glowRadius
                )
            )

            // Draw core
            let coreRect = CGRect(
                x: p.x - p.radius, y: p.y - p.radius,
                width: p.radius * 2, height: p.radius * 2
            )
            context.fill(
                Path(ellipseIn: coreRect),
                with: .radialGradient(
                    Gradient(colors: [
                        .white.opacity(0.8),
                        particleColor,
                        particleColor.opacity(0)
                    ]),
                    center: CGPoint(x: p.x, y: p.y),
                    startRadius: 0,
                    endRadius: p.radius
                )
            )
        }
    }

    private func initializeParticles(state: inout VisualizationAnimationState, size: CGSize) {
        state.particles = (0..<particleCount).map { i in
            AlchemyParticle(
                x: Double.random(in: 0...size.width),
                y: Double.random(in: 0...size.height),
                vx: Double.random(in: -1...1),
                vy: Double.random(in: -1...1),
                radius: Double.random(in: 4...10),
                baseRadius: Double.random(in: 4...10),
                hue: Double.random(in: 0...1),
                frequencyBand: i % 3
            )
        }
    }

    private func averageEnergy(_ levels: [Float], from: Int, to: Int) -> Float {
        guard to > from else { return 0 }
        var sum: Float = 0
        for i in from..<min(to, levels.count) {
            sum += levels[i]
        }
        return sum / Float(to - from)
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
