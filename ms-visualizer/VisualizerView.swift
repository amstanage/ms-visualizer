//
//  VisualizerView.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

/// Renders the selected visualization style using a SwiftUI Canvas.
/// Dispatches drawing to the appropriate renderer based on the active style.
struct VisualizerView: View {
    var audioEngine: AudioEngine
    var style: VisualizationStyle

    @State private var animationState = VisualizationAnimationState()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                // Pull smoothed data each frame
                audioEngine.updateLevels()

                let data = VisualizationData(
                    barLevels: audioEngine.barLevels,
                    peakLevels: audioEngine.peakLevels,
                    waveformSamples: audioEngine.waveformSamples,
                    overallEnergy: audioEngine.overallEnergy
                )

                let renderer: any VisualizationRenderer = rendererForStyle(style)
                renderer.draw(
                    in: &context,
                    size: size,
                    data: data,
                    state: &animationState,
                    timestamp: timeline.date
                )
            }
        }
        .background(backgroundColor)
        .onChange(of: style) {
            animationState.reset()
        }
    }

    private func rendererForStyle(_ style: VisualizationStyle) -> any VisualizationRenderer {
        switch style {
        case .bars:
            return BarsRenderer()
        case .oceanMist:
            return OceanMistRenderer()
        case .scope:
            return ScopeRenderer()
        case .alchemy:
            return AlchemyRenderer()
        case .battery:
            return BatteryRenderer()
        }
    }

    private var backgroundColor: Color {
        switch style {
        case .bars:
            return .black
        case .oceanMist:
            return Color(red: 0.02, green: 0.05, blue: 0.15)
        case .scope:
            return .black
        case .alchemy:
            return Color(red: 0.05, green: 0.02, blue: 0.1)
        case .battery:
            return Color(red: 0.02, green: 0.03, blue: 0.1)
        }
    }
}
