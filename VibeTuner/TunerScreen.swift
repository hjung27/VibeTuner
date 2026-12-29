import MicrophonePitchDetector
import SwiftUI

@MainActor
struct TunerScreen: View {
    @StateObject private var detector = MicrophonePitchDetector()
    #if os(iOS)
    @StateObject private var haptics = HapticManager()
    #endif
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @AppStorage("modifierPreference") private var modifierPreference = ModifierPreference.preferSharps
    @AppStorage("selectedTransposition") private var selectedTransposition = 0
    @AppStorage("HidesTranspositionMenu") private var hidesTranspositionMenu = true
    @AppStorage("tuningMode") private var mode = TuningMode.guitar
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("tuningChimeEnabled") private var tuningChimeEnabled = true
    @State private var showsPrivacy = false
    @State private var wantsListening = true

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 18) {
                    header
                    Picker("Tuning mode", selection: $mode) {
                        Text("Guitar").tag(TuningMode.guitar)
                        Text("Chromatic").tag(TuningMode.chromatic)
                    }
                    .pickerStyle(.segmented)
                    if mode == .chromatic, !hidesTranspositionMenu {
                        TranspositionMenu(selectedTransposition: $selectedTransposition)
                    }
                    TunerView(
                        tunerData: detector.pitch.map { TunerData(pitch: $0, mode: mode) },
                        modifierPreference: modifierPreference,
                        selectedTransposition: mode == .chromatic ? selectedTransposition : 0
                    )
                    .frame(maxHeight: .infinity)
                    controls
                }
                .padding(20)
                .frame(maxWidth: 460)
                .frame(minHeight: geometry.size.height)
                .frame(maxWidth: .infinity)
            }
        }
        .task {
            if wantsListening, scenePhase == .active, detector.state == .idle {
                await detector.activate()
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background { detector.stop() }
            if phase == .active, wantsListening, detector.state == .idle {
                Task { await detector.activate() }
            }
            updateIdleTimer()
        }
        .onChange(of: detector.state) { _ in updateIdleTimer() }
        .onReceive(detector.$pitch) { pitch in
            #if os(iOS)
            let match = pitch.map { TunerData(pitch: $0, mode: mode).closestNote }
            haptics.update(
                scenePhase == .active && !showsPrivacy ? match : nil,
                vibrates: hapticsEnabled, playsChime: tuningChimeEnabled
            )
            #endif
        }
        .onChange(of: mode) { _ in resetHaptics() }
        .onChange(of: hapticsEnabled) { _ in resetHaptics() }
        .onDisappear {
            detector.stop()
            updateIdleTimer()
        }
        .sheet(isPresented: $showsPrivacy) { privacyPolicy }
    }

    private var header: some View {
        HStack {
            Text("VibeTuner")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Menu {
                #if os(iOS)
                Toggle("Tuning haptics", isOn: $hapticsEnabled)
                Toggle("In-tune chime", isOn: $tuningChimeEnabled)
                #endif
                Picker("Note spelling", selection: $modifierPreference) {
                    Text("Sharps").tag(ModifierPreference.preferSharps)
                    Text("Flats").tag(ModifierPreference.preferFlats)
                }
                Toggle("Show transposition", isOn: Binding(
                    get: { !hidesTranspositionMenu },
                    set: { hidesTranspositionMenu = !$0 }
                ))
                Button("Privacy policy") { showsPrivacy = true }
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Tuner settings")
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if let status {
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button(action: toggleListening) {
                Label(actionTitle, systemImage: detector.state == .listening ? "stop.fill" : "mic.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(detector.state == .starting)
            #if os(iOS)
            if detector.state == .denied {
                Button("Open Settings") {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    openURL(url)
                }
                .controlSize(.large)
            }
            #endif
        }
    }

    private var actionTitle: LocalizedStringKey {
        switch detector.state {
        case .idle: "Start tuning"
        case .starting: "Starting…"
        case .listening: "Stop listening"
        case .interrupted: "Resume tuning"
        case .denied, .unavailable: "Try again"
        }
    }

    private var status: LocalizedStringKey? {
        switch detector.state {
        case .idle: "Microphone audio is processed on your device."
        case .starting: nil
        case .listening: detector.pitch == nil ? "Listening. Play one note at a time." : nil
        case .denied: "Allow microphone access in Settings, then try again."
        case .unavailable: "The microphone couldn’t start. Check your audio input and try again."
        case .interrupted: "Listening paused because the audio input changed or was interrupted."
        }
    }

    private func toggleListening() {
        if detector.state == .listening {
            wantsListening = false
            detector.stop()
        } else {
            wantsListening = true
            Task { await detector.activate() }
        }
    }

    private func resetHaptics() {
        #if os(iOS)
        haptics.reset()
        #endif
    }

    private func updateIdleTimer() {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = detector.state == .listening && scenePhase == .active
        #endif
    }

    private var privacyPolicy: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("VibeTuner uses the microphone to detect your instrument’s pitch while listening. Audio is processed on your device and is never saved or transmitted.")
                    Text("VibeTuner has no accounts, analytics, or advertising. Your tuner preferences stay on your device. Delete the app to remove them.")
                    Text("Tap Stop Listening to end microphone access. You can revoke permission in the Settings app at any time.")
                    Link("Read the privacy policy online", destination: URL(string: "https://vibetunerapp.wordpress.com/privacy-policy/")!)
                }
                .frame(maxWidth: 460, alignment: .leading)
                .padding()
            }
            .navigationTitle("Privacy Policy")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showsPrivacy = false }
                }
            }
        }
    }
}
