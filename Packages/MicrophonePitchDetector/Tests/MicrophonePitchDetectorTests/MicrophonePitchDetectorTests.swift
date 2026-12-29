import AVFoundation
import MicrophonePitchDetector
import PitchRecording
import XCTest

final class MicrophonePitchDetectorTests: XCTestCase {
    func testPitchWithUnevenTapBuffersAtCommonInputRates() throws {
        for rate in [44_100.0, 48_000, 96_000] {
            for frequency in [41.20, 82.41, 110.0, 146.83, 196, 246.94, 329.63, 440, 4_186] {
                let tracker = PitchTracker(sampleRate: rate)
                let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1))
                let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1_031))
                let samples = try XCTUnwrap(buffer.floatChannelData)[0]
                var frame = 0
                var pitch: Double?
                for index in 0..<24 {
                    buffer.frameLength = index.isMultiple(of: 2) ? 713 : 1_031
                    for offset in 0..<Int(buffer.frameLength) {
                        let phase = 2 * Double.pi * frequency * Double(frame + offset) / rate
                        samples[offset] = Float(0.2 * sin(phase) + 0.06 * sin(2 * phase))
                    }
                    frame += Int(buffer.frameLength)
                    pitch = tracker.getPitch(from: buffer)
                }
                let detected = try XCTUnwrap(pitch, "\(rate) Hz input, tone \(frequency) Hz")
                XCTAssertLessThan(abs(1_200 * log2(detected / frequency)), 6)

                for offset in 0..<Int(buffer.frameLength) { samples[offset] = 0 }
                for _ in 0..<24 { pitch = tracker.getPitch(from: buffer) }
                XCTAssertNil(pitch)
            }
        }
    }

    func testRecordedNotesAcrossRegisters() throws {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/piano")
        for (name, expected) in [
            ("E1", 41.20), ("E2", 82.41), ("A2", 110.00), ("D3", 146.83),
            ("G3", 196.00), ("B3", 246.94), ("E4", 329.63), ("A4", 440.00),
            ("C6", 1_046.50), ("C7", 2_093.00)
        ] {
            let recording = try PitchRecording.record(file: folder.appendingPathComponent("\(name).mp3"))
            let voiced = recording.entries.prefix(8).compactMap(\.pitch)
            let accurate = voiced.filter { abs(1_200 * log2($0 / expected)) < 30 }
            XCTAssertGreaterThanOrEqual(accurate.count, 2, "\(name): \(voiced)")
            XCTAssertGreaterThanOrEqual(accurate.count * 4, voiced.count * 3, "\(name): \(voiced)")
        }
    }
}
