import AppKit
import Carbon.HIToolbox

extension NSEvent {
    /// `charactersIgnoringModifiers` as a Latin keyboard layout would type it, for matching shortcuts like ⌘W.
    ///
    /// `charactersIgnoringModifiers` follows the selected input source, so with Korean, Russian, Greek, Hebrew…
    /// selected the W key reads "ㅈ", "ц", "ς", "'" and the Q key may read ";" or "/", so ⌘W and ⌘Q wouldn't match.
    /// macOS menus handle this the same way: a Latin (ASCII-capable) input source keeps its own characters,
    /// so Dvorak's ⌘W stays on the key that types w; any other input source reads the key on the user's
    /// ASCII-capable layout (ABC, Dvorak, …).
    var latinCharactersIgnoringModifiers: String? {
        Self.latinCharacters(characters: charactersIgnoringModifiers, keyCode: keyCode,
                             shift: modifierFlags.contains(.shift),
                             selectedIsASCIICapable: Self.selectedInputSourceIsASCIICapable)
    }

    /// The rule behind `latinCharactersIgnoringModifiers`, apart from the system state it reads.
    static func latinCharacters(characters: String?, keyCode: UInt16, shift: Bool,
                                selectedIsASCIICapable: Bool) -> String? {
        if selectedIsASCIICapable { return characters }
        return asciiCapableCharacters(keyCode: keyCode, shift: shift)
            ?? qwertyLetters[Int(keyCode)].map { shift ? $0.uppercased() : $0 }
            ?? characters
    }

    /// Whether the selected keyboard or input method types Latin characters (ABC, Dvorak, AZERTY…),
    /// as opposed to Korean, Russian, Greek, Hebrew, Pinyin…
    private static var selectedInputSourceIsASCIICapable: Bool {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsASCIICapable) else { return true }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(property).takeUnretainedValue())
    }

    /// What the key types on the user's current ASCII-capable layout, with or without Shift.
    private static func asciiCapableCharacters(keyCode: UInt16, shift: Bool) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let layoutData = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return layoutData.withUnsafeBytes { bytes -> String? in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            var deadKeyState: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let modifiers = shift ? UInt32(shiftKey >> 8) & 0xFF : 0
            let status = UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), modifiers, UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState,
                                        characters.count, &length, &characters)
            guard status == noErr, length > 0 else { return nil }
            let result = String(utf16CodeUnits: characters, count: length)
            return result.unicodeScalars.allSatisfy(\.isASCII) ? result : nil
        }
    }

    /// Last resort, if no ASCII-capable layout can be read: the letter at each key's ANSI (QWERTY) position.
    private static let qwertyLetters: [Int: String] = [
        kVK_ANSI_A: "a", kVK_ANSI_B: "b", kVK_ANSI_C: "c", kVK_ANSI_D: "d", kVK_ANSI_E: "e", kVK_ANSI_F: "f",
        kVK_ANSI_G: "g", kVK_ANSI_H: "h", kVK_ANSI_I: "i", kVK_ANSI_J: "j", kVK_ANSI_K: "k", kVK_ANSI_L: "l",
        kVK_ANSI_M: "m", kVK_ANSI_N: "n", kVK_ANSI_O: "o", kVK_ANSI_P: "p", kVK_ANSI_Q: "q", kVK_ANSI_R: "r",
        kVK_ANSI_S: "s", kVK_ANSI_T: "t", kVK_ANSI_U: "u", kVK_ANSI_V: "v", kVK_ANSI_W: "w", kVK_ANSI_X: "x",
        kVK_ANSI_Y: "y", kVK_ANSI_Z: "z",
    ]
}
