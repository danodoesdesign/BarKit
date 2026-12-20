import AppKit
import Testing

@testable import BarKit

@Suite("Media keys")
struct MediaKeyTests {
    @Test("Raw values are the system key types")
    func rawValues() {
        #expect(MediaKey.brightnessUp.rawValue == 2)
        #expect(MediaKey.brightnessDown.rawValue == 3)
        #expect(MediaKey.mute.rawValue == 7)
        #expect(MediaKey.play.rawValue == 16)
        #expect(MediaKey.allCases.count == 8)
    }

    @Test("Every key has a distinct name")
    func names() {
        let names = MediaKey.allCases.map(\.name)
        #expect(Set(names).count == names.count)
        #expect(MediaKey.brightnessUp.name == "Brightness Up")
        #expect(names.allSatisfy { !$0.isEmpty })
    }

    @Test("data1 carries the key in the high word and the state in bits 8 to 15")
    func decodesData1() throws {
        let down = try #require(MediaKey.mediaKeyEvent(data1: (3 << 16) | (0x0A << 8)))
        #expect(down.key == .brightnessDown)
        #expect(down.isDown)

        let up = try #require(MediaKey.mediaKeyEvent(data1: (16 << 16) | (0x0B << 8)))
        #expect(up.key == .play)
        #expect(!up.isDown)

        // The low byte is the repeat count and must not disturb the decode.
        let repeated = try #require(MediaKey.mediaKeyEvent(data1: (0 << 16) | (0x0A << 8) | 0x01))
        #expect(repeated.key == .volumeUp)
        #expect(repeated.isDown)
    }

    @Test("Unknown keys and states decode to nothing")
    func rejectsUnknown() {
        #expect(MediaKey.mediaKeyEvent(data1: (99 << 16) | (0x0A << 8)) == nil)
        #expect(MediaKey.mediaKeyEvent(data1: (2 << 16) | (0x0C << 8)) == nil)
    }

    @Test("Only auxiliary-control system events decode")
    func decodesEvents() throws {
        let data1 = (2 << 16) | (0x0A << 8)
        let media = try #require(systemEvent(subtype: 8, data1: data1))
        let decoded = try #require(MediaKey.mediaKeyEvent(from: media))
        #expect(decoded.key == .brightnessUp)
        #expect(decoded.isDown)

        let other = try #require(systemEvent(subtype: 7, data1: data1))
        #expect(MediaKey.mediaKeyEvent(from: other) == nil)

        let key = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0
            ))
        #expect(MediaKey.mediaKeyEvent(from: key) == nil)
    }

    private func systemEvent(subtype: Int16, data1: Int) -> NSEvent? {
        NSEvent.otherEvent(
            with: .systemDefined, location: .zero, modifierFlags: [],
            timestamp: 0, windowNumber: 0, context: nil, subtype: subtype, data1: data1, data2: 0
        )
    }
}
