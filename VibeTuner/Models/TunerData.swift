enum TuningMode: String, CaseIterable {
    case guitar
    case chromatic
}

struct TunerData {
    let pitch: Frequency
    let closestNote: ScaleNote.Match

    init(pitch: Double = 445, mode: TuningMode = .chromatic) {
        let frequency = Frequency(floatLiteral: pitch)
        self.pitch = frequency
        switch mode {
        case .chromatic:
            closestNote = ScaleNote.closestNote(to: frequency)
        case .guitar:
            let string = Self.standardStrings.min {
                abs($0.frequency.distance(to: frequency).cents) < abs($1.frequency.distance(to: frequency).cents)
            }!
            closestNote = .init(
                note: string.note, octave: string.octave, distance: string.frequency.distance(to: frequency)
            )
        }
    }

    private static let standardStrings: [ScaleNote.Match] = [
        .init(note: .E, octave: 2, distance: 0),
        .init(note: .A, octave: 2, distance: 0),
        .init(note: .D, octave: 3, distance: 0),
        .init(note: .G, octave: 3, distance: 0),
        .init(note: .B, octave: 3, distance: 0),
        .init(note: .E, octave: 4, distance: 0)
    ]
}
