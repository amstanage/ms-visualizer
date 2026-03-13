//
//  AudioEngine.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import AVFoundation
import Accelerate
import ScreenCaptureKit

// MARK: - FFT Processor (runs entirely on audio thread, no MainActor)

/// Encapsulates all FFT processing state. Accessed only from the audio capture queue.
/// The only shared state is `rawMagnitudes` protected by a lock.
nonisolated final class FFTProcessor: @unchecked Sendable {

    private let fftSize = 4096
    private let log2n = vDSP_Length(12) // log2(4096)
    private let barCount = 32

    // FFT resources
    private var fftSetup: FFTSetup?
    private var hannWindow: [Float]
    private var realBuffer: [Float]
    private var imagBuffer: [Float]
    private var fftSamples: [Float]

    // Logarithmic bin mapping
    private var binRanges: [(low: Int, high: Int)] = []

    private let waveformSampleCount = 1024

    // Lock-protected output: written on audio thread, read on main thread
    private var magnitudeLock = os_unfair_lock()
    private var rawMagnitudes: [Float]
    private var rawWaveformSamples: [Float]

    init() {
        hannWindow = [Float](repeating: 0, count: fftSize)
        realBuffer = [Float](repeating: 0, count: fftSize / 2)
        imagBuffer = [Float](repeating: 0, count: fftSize / 2)
        fftSamples = [Float](repeating: 0, count: fftSize)
        rawMagnitudes = [Float](repeating: 0, count: barCount)
        rawWaveformSamples = [Float](repeating: 0, count: waveformSampleCount)

        fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))
        vDSP_hann_window(&hannWindow, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))
    }

    deinit {
        if let fftSetup {
            vDSP_destroy_fftsetup(fftSetup)
        }
    }

    func configureBinRanges(sampleRate: Double) {
        let minFreq = 20.0
        let maxFreq = min(20000.0, sampleRate / 2.0)
        let logMin = log10(minFreq)
        let logMax = log10(maxFreq)

        binRanges = (0..<barCount).map { i in
            let lowFreq = pow(10.0, logMin + (logMax - logMin) * Double(i) / Double(barCount))
            let highFreq = pow(10.0, logMin + (logMax - logMin) * Double(i + 1) / Double(barCount))
            let lowBin = max(1, Int(lowFreq * Double(fftSize) / sampleRate))
            let highBin = min(fftSize / 2 - 1, Int(highFreq * Double(fftSize) / sampleRate))
            return (lowBin, max(lowBin, highBin))
        }
    }

    /// Read the latest magnitudes (thread-safe). Called from main thread.
    func readMagnitudes() -> [Float] {
        os_unfair_lock_lock(&magnitudeLock)
        let result = rawMagnitudes
        os_unfair_lock_unlock(&magnitudeLock)
        return result
    }

    /// Read the latest raw waveform samples (thread-safe). Called from main thread.
    func readWaveformSamples() -> [Float] {
        os_unfair_lock_lock(&magnitudeLock)
        let result = rawWaveformSamples
        os_unfair_lock_unlock(&magnitudeLock)
        return result
    }

    /// Process an audio sample buffer from ScreenCaptureKit. Called on audio queue.
    func process(_ sampleBuf: CMSampleBuffer) {
        guard let formatDesc = sampleBuf.formatDescription,
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc)?.pointee else {
            return
        }

        guard let blockBuffer = sampleBuf.dataBuffer else { return }

        var totalLength = 0
        var dataPointer: UnsafeMutablePointer<CChar>?
        let status = CMBlockBufferGetDataPointer(
            blockBuffer, atOffset: 0, lengthAtOffsetOut: nil,
            totalLengthOut: &totalLength, dataPointerOut: &dataPointer
        )
        guard status == kCMBlockBufferNoErr, let dataPointer else { return }

        let sampleCount = totalLength / MemoryLayout<Float>.size
        guard sampleCount > 0 else { return }

        let floatPointer = UnsafeRawPointer(dataPointer).bindMemory(to: Float.self, capacity: sampleCount)
        let samplesToUse = min(sampleCount, fftSize)

        // Copy samples, zero-pad if needed
        fftSamples = [Float](repeating: 0, count: fftSize)
        for i in 0..<samplesToUse {
            fftSamples[i] = floatPointer[i]
        }

        // Handle multi-channel interleaved audio
        let channelCount = Int(asbd.mChannelsPerFrame)
        let isNonInterleaved = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
        if channelCount > 1 && !isNonInterleaved {
            var monoSamples = [Float](repeating: 0, count: fftSize)
            let monoCount = min(sampleCount / channelCount, fftSize)
            for i in 0..<monoCount {
                monoSamples[i] = fftSamples[i * channelCount]
            }
            fftSamples = monoSamples
        }

        // Capture raw waveform BEFORE windowing (for Scope visualization)
        var waveform = [Float](repeating: 0, count: waveformSampleCount)
        let waveformCount = min(fftSize, waveformSampleCount)
        for i in 0..<waveformCount {
            waveform[i] = fftSamples[i]
        }

        // Apply Hann window
        vDSP_vmul(fftSamples, 1, hannWindow, 1, &fftSamples, 1, vDSP_Length(fftSize))

        // Perform FFT
        let halfSize = fftSize / 2
        realBuffer = [Float](repeating: 0, count: halfSize)
        imagBuffer = [Float](repeating: 0, count: halfSize)

        realBuffer.withUnsafeMutableBufferPointer { realBuf in
            imagBuffer.withUnsafeMutableBufferPointer { imagBuf in
                var splitComplex = DSPSplitComplex(
                    realp: realBuf.baseAddress!,
                    imagp: imagBuf.baseAddress!
                )

                // Convert real signal to split complex
                fftSamples.withUnsafeBufferPointer { sampBuf in
                    sampBuf.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfSize) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &splitComplex, 1, vDSP_Length(halfSize))
                    }
                }

                // Forward FFT
                guard let setup = fftSetup else { return }
                vDSP_fft_zrip(setup, &splitComplex, 1, log2n, FFTDirection(FFT_FORWARD))

                // Compute magnitudes
                var magnitudes = [Float](repeating: 0, count: halfSize)
                vDSP_zvmags(&splitComplex, 1, &magnitudes, 1, vDSP_Length(halfSize))

                // Scale
                var scale = Float(1.0 / Float(fftSize * 2))
                vDSP_vsmul(magnitudes, 1, &scale, &magnitudes, 1, vDSP_Length(halfSize))

                // Group into bars using logarithmic bin ranges
                var bars = [Float](repeating: 0, count: barCount)
                for i in 0..<barCount {
                    guard i < binRanges.count else { break }
                    let range = binRanges[i]
                    var maxVal: Float = 0
                    for bin in range.low...range.high {
                        if bin < halfSize {
                            maxVal = max(maxVal, magnitudes[bin])
                        }
                    }
                    let db = 10.0 * log10(max(maxVal, 1e-10))
                    let normalized = max(0, min(1, (db + 60) / 60))
                    bars[i] = normalized
                }

                // Write to shared buffer under lock
                os_unfair_lock_lock(&magnitudeLock)
                rawMagnitudes = bars
                rawWaveformSamples = waveform
                os_unfair_lock_unlock(&magnitudeLock)
            }
        }
    }
}

// MARK: - AudioEngine (MainActor-isolated, owns the observable state)

/// Captures system audio output via ScreenCaptureKit and exposes
/// smoothed frequency bar levels for visualization.
@Observable
final class AudioEngine: NSObject {

    // MARK: - Constants

    nonisolated static let barCount = 32
    private static let attackFactor: Float = 0.4
    private static let releaseFactor: Float = 0.92
    private static let peakDecay: Float = 0.985
    private static let peakDropSpeed: Float = 0.008

    // MARK: - Observable Properties

    var barLevels: [Float] = Array(repeating: 0, count: barCount)
    var peakLevels: [Float] = Array(repeating: 0, count: barCount)
    var waveformSamples: [Float] = Array(repeating: 0, count: 1024)
    var overallEnergy: Float = 0
    var isRunning = false
    var errorMessage: String?

    // MARK: - Private State

    private let fftProcessor = FFTProcessor()
    private var stream: SCStream?
    private var streamOutput: AudioStreamOutput?

    // MARK: - Lifecycle

    func start() async {
        guard !isRunning else { return }
        errorMessage = nil

        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            guard let display = content.displays.first else {
                errorMessage = "No displays found."
                return
            }

            let excludedApps = content.applications.filter { app in
                app.bundleIdentifier == Bundle.main.bundleIdentifier
            }

            let filter = SCContentFilter(
                display: display,
                excludingApplications: excludedApps,
                exceptingWindows: []
            )

            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 48000
            config.channelCount = 1

            // Minimal video config since we only need audio
            config.width = 2
            config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)

            fftProcessor.configureBinRanges(sampleRate: Double(config.sampleRate))

            let newStream = SCStream(filter: filter, configuration: config, delegate: nil)

            let output = AudioStreamOutput(processor: fftProcessor)
            try newStream.addStreamOutput(
                output, type: .audio,
                sampleHandlerQueue: DispatchQueue(label: "audio.capture", qos: .userInteractive)
            )

            streamOutput = output
            stream = newStream

            try await newStream.startCapture()
            isRunning = true
        } catch {
            let nsError = error as NSError
            if nsError.domain == "com.apple.ScreenCaptureKit.SCStreamError" || error.localizedDescription.lowercased().contains("permission") {
                errorMessage = "Screen Recording permission is required.\nGo to System Settings > Privacy & Security > Screen Recording,\nenable ms-visualizer, then click Retry."
            } else {
                errorMessage = "Failed to capture audio: \(error.localizedDescription)"
            }
            print("Audio capture error: \(error)")
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false

        let capturedStream = stream
        stream = nil
        streamOutput = nil

        Task.detached {
            try? await capturedStream?.stopCapture()
        }
    }

    // MARK: - UI Update (called from TimelineView on main thread)

    func updateLevels() {
        let count = AudioEngine.barCount
        let newRaw = fftProcessor.readMagnitudes()

        for i in 0..<count {
            let target = newRaw[i]
            if target > barLevels[i] {
                barLevels[i] = barLevels[i] + (target - barLevels[i]) * AudioEngine.attackFactor
            } else {
                barLevels[i] = barLevels[i] * AudioEngine.releaseFactor
            }
            barLevels[i] = max(0, min(1, barLevels[i]))

            if barLevels[i] > peakLevels[i] {
                peakLevels[i] = barLevels[i]
            } else {
                peakLevels[i] = max(0, peakLevels[i] * AudioEngine.peakDecay - AudioEngine.peakDropSpeed)
            }
        }

        // Update waveform samples for Scope visualization
        waveformSamples = fftProcessor.readWaveformSamples()

        // Compute overall energy (RMS of bar levels) for effects
        var sumSquares: Float = 0
        for i in 0..<count {
            sumSquares += barLevels[i] * barLevels[i]
        }
        overallEnergy = sqrt(sumSquares / Float(count))
    }
}

// MARK: - ScreenCaptureKit Stream Output

/// Receives audio sample buffers from ScreenCaptureKit on a background queue
/// and forwards them to the FFTProcessor for analysis.
final class AudioStreamOutput: NSObject, SCStreamOutput, @unchecked Sendable {

    private let processor: FFTProcessor

    init(processor: FFTProcessor) {
        self.processor = processor
    }

    nonisolated func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        guard sampleBuffer.isValid else { return }
        processor.process(sampleBuffer)
    }
}
