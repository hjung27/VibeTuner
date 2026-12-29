import Accelerate
import AVFoundation

/// Monophonic pitch from peaks in the normalized autocorrelation of a rolling window.
public final class PitchTracker {
    public static let defaultBufferSize: UInt32 = 4_096

    private let sampleRate: Double
    private let windowSize: Int
    private let fftOrder: vDSP_Length
    private let fft: FFTSetupD
    private let minimumLag: Int
    private let maximumLag: Int
    private var samples: [Double]
    private var real: [Double]
    private var imaginary: [Double]
    private var energy: [Double]
    private var scores: [Double]
    private var writeIndex = 0
    private var untilAnalysis: Int
    private var latestPitch: Double?

    public init(sampleRate: Double) {
        self.sampleRate = sampleRate
        let order = sampleRate > 96_000 ? 14 : (sampleRate > 48_000 ? 13 : 12)
        let size = 1 << order
        windowSize = size
        untilAnalysis = size
        fftOrder = vDSP_Length(order + 1)
        guard let fft = vDSP_create_fftsetupD(fftOrder, FFTRadix(kFFTRadix2)) else {
            preconditionFailure("Could not initialize pitch analysis FFT")
        }
        self.fft = fft
        minimumLag = max(2, Int(sampleRate / 8_500))
        maximumLag = min(size / 2, Int(sampleRate / 24))
        samples = .init(repeating: 0, count: size)
        real = .init(repeating: 0, count: size * 2)
        imaginary = .init(repeating: 0, count: size * 2)
        energy = .init(repeating: 0, count: size + 1)
        scores = .init(repeating: 0, count: maximumLag + 1)
    }

    deinit {
        vDSP_destroy_fftsetupD(fft)
    }

    public func getPitch(from buffer: AVAudioPCMBuffer) -> Double? {
        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return nil }
        let stride = buffer.stride
        for frame in 0..<Int(buffer.frameLength) {
            samples[writeIndex] = Double(channel[frame * stride])
            writeIndex = (writeIndex + 1) & (windowSize - 1)
            untilAnalysis -= 1
            if untilAnalysis == 0 {
                latestPitch = estimate()
                untilAnalysis = windowSize / 2
            }
        }
        return latestPitch
    }

    private func estimate() -> Double? {
        var total = 0.0
        for sample in samples { total += sample }
        let mean = total / Double(windowSize)
        for frame in 0..<windowSize {
            let sample = samples[(writeIndex + frame) & (windowSize - 1)] - mean
            real[frame] = sample
            energy[frame + 1] = energy[frame] + sample * sample
        }
        // Skip the FFT for silence, low-level input, or non-finite samples.
        guard energy[windowSize] > Double(windowSize) * 0.0015 * 0.0015,
              energy[windowSize].isFinite, minimumLag + 1 < maximumLag else { return nil }

        autocorrelate()
        let totalEnergy = energy[windowSize]
        let inverseScale = 1 / Double(real.count)
        for lag in 0...maximumLag {
            let overlapEnergy = energy[windowSize - lag] + totalEnergy - energy[lag]
            scores[lag] = overlapEnergy > 0 ? 2 * real[lag] * inverseScale / overlapEnergy : 0
        }

        // Ignore the peak at zero. Choose the earliest strong peak so its multiples
        // don't turn a correctly detected note into a lower octave.
        guard let firstCrossing = (1..<maximumLag).first(where: { scores[$0] <= 0 }) else {
            return nil
        }
        let candidateLags = max(minimumLag, firstCrossing + 1)..<maximumLag
        var highest = 0.0
        for lag in candidateLags where isPeak(lag) {
            highest = max(highest, scores[lag])
        }
        guard highest >= 0.75,
              let lag = candidateLags.first(where: { isPeak($0) && scores[$0] >= highest * 0.91 }) else {
            return nil
        }

        let left = scores[lag - 1]
        let center = scores[lag]
        let right = scores[lag + 1]
        let curvature = left - 2 * center + right
        let offset = curvature == 0 ? 0 : 0.5 * (left - right) / curvature
        return sampleRate / (Double(lag) + offset)
    }

    private func isPeak(_ lag: Int) -> Bool {
        scores[lag] >= scores[lag - 1] && scores[lag] > scores[lag + 1]
    }

    private func autocorrelate() {
        let count = real.count
        real.withUnsafeMutableBufferPointer { real in
            imaginary.withUnsafeMutableBufferPointer { imaginary in
                let re = real.baseAddress!
                let im = imaginary.baseAddress!
                vDSP_vclrD(re + windowSize, 1, vDSP_Length(count - windowSize))
                vDSP_vclrD(im, 1, vDSP_Length(count))
                var split = DSPDoubleSplitComplex(realp: re, imagp: im)
                vDSP_fft_zipD(fft, &split, 1, fftOrder, FFTDirection(FFT_FORWARD))
                for index in 0..<count {
                    re[index] = re[index] * re[index] + im[index] * im[index]
                    im[index] = 0
                }
                vDSP_fft_zipD(fft, &split, 1, fftOrder, FFTDirection(FFT_INVERSE))
            }
        }
    }
}
