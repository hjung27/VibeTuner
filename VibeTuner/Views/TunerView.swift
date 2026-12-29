import SwiftUI

struct TunerView: View {
    let tunerData: TunerData?
    let modifierPreference: ModifierPreference
    let selectedTransposition: Int

    private var match: ScaleNote.Match? {
        let transposition = ScaleNote(rawValue: selectedTransposition) ?? .C
        return tunerData?.closestNote.inTransposition(transposition)
    }

    var body: some View {
        VStack(spacing: 6) {
            if let match, let tunerData {
                MatchedNoteView(match: match, modifierPreference: modifierPreference)
                    .accessibilityLabel("Note")
                    .accessibilityValue("\(match.names(for: modifierPreference)) \(match.octave)")
                Text(tunerData.pitch.localizedString())
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            } else {
                Text("–")
                    .font(.system(size: 110, weight: .semibold, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }

            NoteTicks(tunerData: tunerData, showFrequencyText: false)
                .padding(.horizontal, 6)
                .accessibilityHidden(true)
            Text(tuningStatus)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.primary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var tuningStatus: LocalizedStringKey {
        guard let distance = match?.distance else { return "No pitch detected" }
        guard distance.isPerceptible else { return "In tune" }
        let cents = Int(abs(distance.cents).rounded())
        return distance.isFlat ? "\(cents) cents flat" : "\(cents) cents sharp"
    }
}

private extension ScaleNote.Match {
    func names(for preference: ModifierPreference) -> String {
        (preference == .preferFlats ? note.names.last : note.names.first) ?? ""
    }
}
