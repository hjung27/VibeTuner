import AVFoundation
import Combine

@MainActor
public final class MicrophonePitchDetector: ObservableObject {
    public enum State {
        case idle
        case starting
        case listening
        case denied
        case unavailable
        case interrupted
    }

    @Published public private(set) var state = State.idle
    @Published public private(set) var pitch: Double?

    private var engine: AVAudioEngine?
    private var tap: PitchTap?
    private var activation = UUID()
    private var observers: [NSObjectProtocol] = []
    private var lastDetection: ContinuousClock.Instant?

    public init() {}

    public func activate() async {
        guard state != .starting, state != .listening else { return }
        let request = UUID()
        activation = request
        state = .starting

        let permission = await MicrophoneAccess.getOrRequestPermission()
        guard activation == request else { return }
        guard permission == .granted else {
            state = .denied
            return
        }

        do {
            #if !os(macOS)
            let session = AVAudioSession.sharedInstance()
            #if os(iOS)
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .mixWithOthers])
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            #else
            try session.setCategory(.record, mode: .measurement)
            #endif
            try session.setActive(true)
            #endif

            let engine = AVAudioEngine()
            self.engine = engine
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                finish(with: .unavailable)
                return
            }
            let tap = PitchTap(input, sampleRate: format.sampleRate) { [weak self] frequency in
                Task { @MainActor in
                    guard let self, self.activation == request, self.state == .listening else { return }
                    self.receive(frequency)
                }
            }
            self.tap = tap
            tap.start()
            try engine.start()
            observeInterruption(.AVAudioEngineConfigurationChange, object: engine, activation: request)
            #if !os(macOS)
            observeInterruption(AVAudioSession.interruptionNotification, object: nil, activation: request)
            observeInterruption(AVAudioSession.mediaServicesWereResetNotification, object: nil, activation: request)
            #endif
            state = .listening
        } catch {
            finish(with: .unavailable)
        }
    }

    public func stop() {
        finish(with: .idle)
    }

    private func receive(_ frequency: Double?) {
        let now = ContinuousClock.now
        guard let frequency, (16...8_500).contains(frequency) else {
            if let lastDetection, now - lastDetection > .milliseconds(280) {
                self.lastDetection = nil
                pitch = nil
            }
            return
        }

        lastDetection = now
        if let pitch, abs(log2(frequency / pitch)) < 35.0 / 1_200 {
            // Average nearby measurements in cents. Render a new note immediately.
            self.pitch = pitch * pow(frequency / pitch, 0.45)
        } else {
            pitch = frequency
        }
    }

    private func observeInterruption(_ name: Notification.Name, object: AnyObject?, activation request: UUID) {
        let observer = NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) {
            [weak self] notification in
            #if !os(macOS)
            if notification.name == AVAudioSession.interruptionNotification,
               notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt != AVAudioSession.InterruptionType.began.rawValue {
                return
            }
            #endif
            Task { @MainActor in
                guard let self, self.activation == request, self.state == .listening else { return }
                self.finish(with: .interrupted)
            }
        }
        observers.append(observer)
    }

    private func finish(with newState: State) {
        activation = UUID()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        tap?.stop()
        engine?.stop()
        tap = nil
        engine = nil
        #if !os(macOS)
        if state == .starting || state == .listening {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        #endif
        lastDetection = nil
        if pitch != nil { pitch = nil }
        state = newState
    }
}
