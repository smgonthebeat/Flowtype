import AVFoundation
import XCTest
@testable import VoiceInputApp

final class AudioRecorderTests: XCTestCase {
    func testTranscriptionFileFormatAvoidsHelperResamplingDependency() throws {
        let format = try XCTUnwrap(AudioRecorder.transcriptionFileFormat)

        XCTAssertEqual(format.sampleRate, 16_000)
        XCTAssertEqual(format.channelCount, 1)
        XCTAssertEqual(format.commonFormat, .pcmFormatInt16)
    }

    func testRecordingTailDefaultsToFourHundredMilliseconds() {
        XCTAssertEqual(RecordingTailPolicy.seconds(storedMilliseconds: nil), 0.4, accuracy: 0.0001)
    }

    func testRecordingTailCanBeTurnedOffAndIsCapped() {
        XCTAssertEqual(RecordingTailPolicy.seconds(storedMilliseconds: 0), 0)
        XCTAssertEqual(RecordingTailPolicy.seconds(storedMilliseconds: -50), 0)
        XCTAssertEqual(RecordingTailPolicy.seconds(storedMilliseconds: 250), 0.25, accuracy: 0.0001)
        XCTAssertEqual(RecordingTailPolicy.seconds(storedMilliseconds: 9_000), 1.0, accuracy: 0.0001)
    }
}
