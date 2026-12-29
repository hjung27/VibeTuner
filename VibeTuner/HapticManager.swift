#if os(iOS)
import AVFoundation
import UIKit

@MainActor
final class HapticManager: ObservableObject {
    private enum Feedback: Equatable {
        case flat, inTune, sharp
    }

    private let flat = UIImpactFeedbackGenerator(style: .rigid)
    private let sharp = UIImpactFeedbackGenerator(style: .soft)
    private let success = UINotificationFeedbackGenerator()
    private lazy var chime = Self.makeChime()
    private var target: Frequency?
    private var candidate: Feedback?
    private var candidateSince = ContinuousClock.now
    private var lastFeedback: ContinuousClock.Instant?
    private var confirmedInTune = false

    func update(_ match: ScaleNote.Match?, vibrates: Bool, playsChime: Bool) {
        guard vibrates || playsChime, let match, abs(match.distance.cents) <= 250 else {
            reset()
            return
        }

        if target != match.frequency {
            reset()
            target = match.frequency
        }

        let now = ContinuousClock.now
        let distance = match.distance
        let feedback: Feedback
        if !distance.isPerceptible || (confirmedInTune && abs(distance.cents) <= 9) {
            feedback = .inTune
        } else {
            confirmedInTune = false
            feedback = distance.isFlat ? .flat : .sharp
        }

        if candidate != feedback {
            candidate = feedback
            candidateSince = now
            return
        }
        guard now - candidateSince >= .milliseconds(150) else { return }

        if feedback == .inTune {
            guard !confirmedInTune else { return }
            if vibrates { success.notificationOccurred(.success) }
            if playsChime {
                chime?.currentTime = 0
                chime?.play()
            }
            confirmedInTune = true
        } else {
            guard vibrates else { return }
            let interval = 0.32 + Double(min(abs(distance.cents), 150)) * 0.006
            if let lastFeedback, now - lastFeedback < .seconds(interval) { return }
            (feedback == .flat ? flat : sharp).impactOccurred()
        }
        lastFeedback = now
    }

    func reset() {
        target = nil
        candidate = nil
        confirmedInTune = false
    }

    /// A short, fading notification tone. The envelope keeps the edges click-free.
    private static func makeChime() -> AVAudioPlayer? {
        let sampleRate: UInt32 = 24_000
        let frameCount: UInt32 = 2_400
        var wav = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var value = value.littleEndian
            withUnsafeBytes(of: &value) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: "RIFF".utf8)
        append(36 + frameCount * 2)
        wav.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1)) // PCM
        append(UInt16(1)) // Mono
        append(sampleRate)
        append(sampleRate * 2)
        append(UInt16(2))
        append(UInt16(16))
        wav.append(contentsOf: "data".utf8)
        append(frameCount * 2)
        for frame in 0..<frameCount {
            let progress = Double(frame) / Double(frameCount)
            let envelope = min(1, progress * 25) * pow(1 - progress, 2)
            let phase = 2 * Double.pi * 880 * Double(frame) / Double(sampleRate)
            append(Int16(4_500 * envelope * sin(phase)))
        }
        return try? AVAudioPlayer(data: wav)
    }
}
#endif
