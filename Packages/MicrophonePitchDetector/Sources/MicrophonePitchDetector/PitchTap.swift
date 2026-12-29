import AVFoundation

/// Tap to do pitch tracking on any node.
final class PitchTap {
    private let input: AVAudioInputNode
    private let tracker: PitchTracker
    private let handler: (Double?) -> Void

    init(_ input: AVAudioInputNode, sampleRate: Double, handler: @escaping (Double?) -> Void) {
        self.input = input
        tracker = PitchTracker(sampleRate: sampleRate)
        self.handler = handler
    }

    func start() {
        input.installTap(onBus: 0, bufferSize: 2_048, format: nil) { [weak self] buffer, _ in
            guard let self else { return }
            handler(tracker.getPitch(from: buffer))
        }
    }

    func stop() {
        input.removeTap(onBus: 0)
    }
}
