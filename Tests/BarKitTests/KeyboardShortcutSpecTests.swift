import AppKit
import Testing

@testable import BarKit

@Suite("Keyboard shortcut specs")
struct KeyboardShortcutSpecTests {
    private let commandOption: NSEvent.ModifierFlags = [.command, .option]

    @Test("Specs encode and decode, keeping only real modifiers")
    func encoding() {
        let spec = KeyboardShortcutSpec(key: .keyCode(122), modifiers: [.command, .option, .numericPad])
        #expect(spec.modifiers == [.command, .option])
        #expect(KeyboardShortcutSpec(encoded: spec.encoded) == spec)

        let brightnessUp = KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: commandOption)
        #expect(KeyboardShortcutSpec(encoded: brightnessUp.encoded) == brightnessUp)
        let mute = KeyboardShortcutSpec(key: .mediaKey(.mute), modifiers: [.control])
        #expect(KeyboardShortcutSpec(encoded: mute.encoded) == mute)

        #expect(KeyboardShortcutSpec(encoded: "garbage") == nil)
        #expect(KeyboardShortcutSpec(encoded: "0:kx") == nil)
        #expect(KeyboardShortcutSpec(encoded: "0:x9") == nil)
        #expect(KeyboardShortcutSpec(encoded: "0:m999") == nil)
    }

    @Test("The stored strings consumers already write keep decoding")
    func storedStrings() {
        // ⌥⌘ is option (1 << 19) | command (1 << 20).
        #expect(commandOption.rawValue == 1_572_864)
        let brightnessUp = KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: commandOption)
        let brightnessDown = KeyboardShortcutSpec(key: .mediaKey(.brightnessDown), modifiers: commandOption)
        let p = KeyboardShortcutSpec(keyCode: 35, modifiers: commandOption)
        #expect(brightnessUp.encoded == "1572864:bu")
        #expect(brightnessDown.encoded == "1572864:bd")
        #expect(p.encoded == "1572864:k35")
        #expect(KeyboardShortcutSpec(encoded: "1572864:bu") == brightnessUp)
        #expect(KeyboardShortcutSpec(encoded: "1572864:bd") == brightnessDown)
        #expect(KeyboardShortcutSpec(encoded: "1572864:k35") == p)
        #expect(KeyboardShortcutSpec(encoded: "0:m7") == KeyboardShortcutSpec(key: .mediaKey(.mute), modifiers: []))
        #expect(KeyboardShortcutSpec(key: .mediaKey(.play), modifiers: []).encoded == "0:m16")
    }

    @Test("The key code initialiser is the key code case")
    func keyCodeInitialiser() {
        let spec = KeyboardShortcutSpec(keyCode: 35, modifiers: commandOption)
        #expect(spec == KeyboardShortcutSpec(key: .keyCode(35), modifiers: commandOption))
        #expect(spec.key == .keyCode(35))
    }

    @Test("Display strings order the modifiers ⌃⌥⇧⌘ and name the key")
    func displayStrings() {
        #expect(KeyboardShortcutSpec(keyCode: 35, modifiers: commandOption).displayString == "⌥⌘P")
        #expect(
            KeyboardShortcutSpec(keyCode: 122, modifiers: [.command, .shift, .control, .option]).displayString
                == "⌃⌥⇧⌘F1")
        #expect(
            KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: commandOption).displayString
                == "⌥⌘Brightness Up")
        #expect(KeyboardShortcutSpec(key: .mediaKey(.brightnessDown), modifiers: []).keyName == "Brightness Down")
        #expect(KeyboardShortcutSpec(keyCode: 200, modifiers: []).keyName == "Key 200")
        #expect(KeyboardShortcutSpec.keyNames[49] == "Space")
    }

    @Test("Matching ignores device-dependent flag bits and respects the key")
    func matching() {
        let up = KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: commandOption)
        let pressed: NSEvent.ModifierFlags = [.command, .option, NSEvent.ModifierFlags(rawValue: 0x100)]
        #expect(up.matches(mediaKey: .brightnessUp, modifiers: pressed))
        #expect(!up.matches(mediaKey: .brightnessDown, modifiers: pressed))
        #expect(!up.matches(mediaKey: .brightnessUp, modifiers: [.command]))
        #expect(!up.matches(keyCode: 2, modifiers: pressed))

        let f1 = KeyboardShortcutSpec(key: .keyCode(122), modifiers: [.control])
        #expect(f1.matches(keyCode: 122, modifiers: [.control, .function]))
        #expect(!f1.matches(keyCode: 120, modifiers: [.control]))
        #expect(!f1.matches(mediaKey: .brightnessUp, modifiers: [.control]))

        let p = KeyboardShortcutSpec(keyCode: 35, modifiers: commandOption)
        #expect(p.matches(keyCode: 35, modifiers: pressed))
        #expect(!p.matches(keyCode: 8, modifiers: pressed))
        #expect(!p.matches(keyCode: 35, modifiers: [.command]))
    }

    @Test("The recorder decodes a media key event only when that key is allowed")
    func recorderMediaKey() throws {
        // NX_KEYTYPE_BRIGHTNESS_UP (2) in the high word, key-down state 0x0A in bits 8 to 15.
        let media = try #require(mediaKeyEvent(data1: (2 << 16) | (0x0A << 8)))
        #expect(
            KeyboardShortcutSpec.from(event: media, allowedMediaKeys: [.brightnessUp, .brightnessDown])
                == KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: commandOption))
        #expect(KeyboardShortcutSpec.from(event: media) == nil, "no media key is allowed by default")
        #expect(KeyboardShortcutSpec.from(event: media, allowedMediaKeys: [.brightnessDown]) == nil)

        // NX_KEYTYPE_PLAY (16): a host that only wants the brightness keys never records Play.
        let play = try #require(mediaKeyEvent(data1: (16 << 16) | (0x0A << 8)))
        #expect(KeyboardShortcutSpec.from(event: play, allowedMediaKeys: [.brightnessUp, .brightnessDown]) == nil)
        #expect(
            KeyboardShortcutSpec.from(event: play, allowedMediaKeys: [.play])
                == KeyboardShortcutSpec(key: .mediaKey(.play), modifiers: commandOption))

        let release = try #require(mediaKeyEvent(data1: (2 << 16) | (0x0B << 8)))
        #expect(KeyboardShortcutSpec.from(event: release, allowedMediaKeys: [.brightnessUp]) == nil)
    }

    @Test("The recorder refuses a bare letter but accepts a chord")
    func recorderEvents() throws {
        let bare = try #require(keyEvent(modifiers: [], characters: "a", keyCode: 0))
        #expect(KeyboardShortcutSpec.from(event: bare) == nil)

        let shifted = try #require(keyEvent(modifiers: [.shift], characters: "A", keyCode: 0))
        #expect(KeyboardShortcutSpec.from(event: shifted) == nil)

        let chord = try #require(keyEvent(modifiers: [.command, .shift], characters: "a", keyCode: 0))
        #expect(KeyboardShortcutSpec.from(event: chord)?.displayString == "⇧⌘A")
    }

    @Test("A function key may stand alone")
    func functionKeyStandsAlone() throws {
        let f5 = try #require(keyEvent(modifiers: [.function], characters: "\u{F705}", keyCode: 96))
        #expect(KeyboardShortcutSpec.from(event: f5) == KeyboardShortcutSpec(keyCode: 96, modifiers: []))
    }

    private func keyEvent(modifiers: NSEvent.ModifierFlags, characters: String, keyCode: UInt16) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
            keyCode: keyCode
        )
    }

    private func mediaKeyEvent(data1: Int) -> NSEvent? {
        NSEvent.otherEvent(
            with: .systemDefined, location: .zero, modifierFlags: commandOption,
            timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: 0
        )
    }
}
