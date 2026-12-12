import AppKit
import Carbon.HIToolbox

extension NSEvent {
    /// `charactersIgnoringModifiers` as a Latin keyboard layout would type it, for matching shortcuts like ⌘W.
    ///
    /// `charactersIgnoringModifiers` follows the selected input source, so with Korean, Russian, Greek, Hebrew…
    /// selected the W key reads "ㅈ", "ц", "ς", "'" and ⌘W wouldn't match. macOS menus fall back to the user's
    /// ASCII-capable layout (ABC, Dvorak, …) for their shortcuts in that case, and so does this. Layouts that
    /// already type ASCII, Dvorak included, keep their own characters.
    var latinCharactersIgnoringModifiers: String? {
        let characters = charactersIgnoringModifiers
        if let characters, characters.unicodeScalars.allSatisfy(\.isASCII) { return characters }
        return Self.asciiCapableCharacters(keyCode: keyCode, shift: modifierFlags.contains(.shift)) ?? characters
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
            return String(utf16CodeUnits: characters, count: length)
        }
    }
}
