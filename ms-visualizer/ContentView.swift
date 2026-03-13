//
//  ContentView.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

struct ContentView: View {
    @State private var audioEngine = AudioEngine()
    @State private var selectedStyle: VisualizationStyle = .bars

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                if let error = audioEngine.errorMessage {
                    errorView(message: error)
                } else {
                    VisualizerView(audioEngine: audioEngine, style: selectedStyle)

                    controlsBar
                }
            }
        }
        .task {
            await audioEngine.start()
        }
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "speaker.slash.fill")
                .font(.system(size: 48))
                .foregroundStyle(.red)
            Text("Audio Capture Unavailable")
                .font(.title2)
                .foregroundStyle(.white)
            Text(message)
                .font(.caption)
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
            Button("Retry") {
                Task {
                    await audioEngine.start()
                }
            }
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .padding()
    }

    private var controlsBar: some View {
        HStack {
            Button {
                if audioEngine.isRunning {
                    audioEngine.stop()
                } else {
                    Task {
                        await audioEngine.start()
                    }
                }
            } label: {
                Image(systemName: audioEngine.isRunning ? "stop.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)

            Spacer()

            // Visualization style picker (WMP-style left/right cycling)
            HStack(spacing: 8) {
                Button {
                    selectedStyle = selectedStyle.previous
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)

                Text(selectedStyle.displayName)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .frame(minWidth: 70)

                Button {
                    selectedStyle = selectedStyle.next
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Circle()
                .fill(audioEngine.isRunning ? .green : .gray)
                .frame(width: 8, height: 8)
            Text(audioEngine.isRunning ? "Listening" : "Paused")
                .font(.caption)
                .foregroundStyle(.gray)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

#Preview {
    ContentView()
}
