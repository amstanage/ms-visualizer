//
//  VisualizationStyle.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

// MARK: - Visualization Style Enum

/// Identifies each available visualization style.
enum VisualizationStyle: String, CaseIterable, Identifiable {
    case bars = "Bars"
    case oceanMist = "Ocean Mist"
    case scope = "Scope"
    case alchemy = "Alchemy"
    case battery = "Battery"

    var id: String { rawValue }
    var displayName: String { rawValue }

    var next: VisualizationStyle {
        let all = Self.allCases
        let idx = all.firstIndex(of: self)!
        let nextIdx = all.index(after: idx)
        return nextIdx == all.endIndex ? all[all.startIndex] : all[nextIdx]
    }

    var previous: VisualizationStyle {
        let all = Self.allCases
        let idx = all.firstIndex(of: self)!
        return idx == all.startIndex ? all[all.index(before: all.endIndex)] : all[all.index(before: idx)]
    }
}

// MARK: - Visualization Data

/// Snapshot of audio data passed to renderers each frame.
struct VisualizationData {
    let barLevels: [Float]
    let peakLevels: [Float]
    let waveformSamples: [Float]
    let overallEnergy: Float
}

// MARK: - Renderer Protocol

/// Contract for a visualization renderer. Each draws into a Canvas GraphicsContext.
protocol VisualizationRenderer {
    func draw(
        in context: inout GraphicsContext,
        size: CGSize,
        data: VisualizationData,
        state: inout VisualizationAnimationState,
        timestamp: Date
    )
}

// MARK: - Animation State

/// Mutable per-frame animation state for visualizations that need persistence.
/// Owned by VisualizerView, reset when switching styles.
final class VisualizationAnimationState {
    // Alchemy
    var particles: [AlchemyParticle] = []
    var colorPhase: Double = 0

    // Battery
    var pulsePhase: Double = 0

    // General
    var lastTimestamp: Date?
    var isInitialized = false

    func reset() {
        particles = []
        colorPhase = 0
        pulsePhase = 0
        lastTimestamp = nil
        isInitialized = false
    }
}

// MARK: - Alchemy Particle

struct AlchemyParticle {
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var radius: Double
    var baseRadius: Double
    var hue: Double
    var frequencyBand: Int // 0=bass, 1=mid, 2=treble
}
