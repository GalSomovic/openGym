import Foundation
import Synchronization

/// The languages the engine speaks, and how the device's language maps onto one of them.
///
/// The engine's text (exercise names and instructions, muscle and equipment words, history
/// lines, the plan builder's advice) comes from openGym's i18n with GymFree's packs: one JSON
/// file per language in `Resources/i18n` (apple/core/gen-i18n.mjs), loaded when the language is
/// applied. iOS's per-app language (Settings → GymFree → Language) and `-AppleLanguages` both
/// show up in `Locale.preferredLanguages`, so following it is enough.
public enum EngineLanguage {
    /// GymFree's languages (LANGS in apple/core/i18n-native.js).
    public static let supported: Set<String> = [
        "en", "de", "de-CH", "es", "fr", "it", "pt", "pt-BR", "pl", "tr", "ru", "uk", "zh", "ko",
        "hi", "th", "hu", "ar", "he", "ja",
    ]

    /// The first of `tags` (BCP 47, most preferred first) the app speaks; English when none.
    public static func match(_ tags: [String]) -> String {
        for tag in tags { if let l = match(tag) { return l } }
        return "en"
    }

    /// One tag as a supported language, or nil: zh-Hans → zh, pt-PT → pt, pt-BR → pt-BR,
    /// de-CH → de-CH, de-AT → de, iw → he.
    public static func match(_ tag: String) -> String? {
        let parts = tag.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
        guard let first = parts.first?.lowercased(), !first.isEmpty else { return nil }
        // A region is two letters or three digits; a script is four letters (Hans, Hant, Latn).
        let region = parts.dropFirst().first { $0.count == 2 || ($0.count == 3 && Int($0) != nil) }?.uppercased()
        switch first {
        case "pt":
            // Apple's bare "pt" is Brazilian Portuguese; any other region reads European Portuguese.
            return region == nil || region == "BR" ? "pt-BR" : "pt"
        case "de":
            return region == "CH" || region == "LI" ? "de-CH" : "de"
        case "zh":
            // The only Chinese pack is Simplified; Traditional readers get it rather than English.
            return "zh"
        case "iw":
            return "he"
        default:
            return supported.contains(first) ? first : nil
        }
    }

    /// The language the app's screens are shown in, for the engine: the app's own localisation
    /// (so a phone in a language GymFree's screens aren't translated into gets English
    /// throughout, not English screens with translated exercise names), in the user's regional
    /// variant of it when they have one.
    public static var device: String {
        guard let app = Bundle.main.preferredLocalizations.first else { return "en" }
        let code = Locale(identifier: app).language.languageCode
        let tag = Locale.preferredLanguages.first { Locale(identifier: $0).language.languageCode == code } ?? app
        return match([tag])
    }

    /// The pack file for a language's strings (de-CH reads de's); nil for English or a missing file.
    public static func packURL(_ pack: String) -> URL? {
        Bundle.module.url(forResource: pack, withExtension: "json", subdirectory: "i18n")
    }
}

/// The language the engine is in.
public struct LanguageState: Codable, Hashable, Sendable {
    public var lang: String
    /// Written right to left (Arabic, Hebrew).
    public var rtl: Bool
    /// The locale openGym formats dates and numbers with ("de-DE", "he-IL").
    public var locale: String

    public static let english = LanguageState(lang: "en", rtl: false, locale: "en-GB")
}

extension Engine {
    /// Switches the engine to `lang`, with the strings in `pack`'s file (nil for English).
    /// A pack that is missing or unreadable leaves the language set and every string English.
    @discardableResult
    public func setLanguage(_ lang: String, pack: String?, showEnglish: Bool = true,
                            englishOnly: Bool = false) throws -> LanguageState {
        let text = pack.flatMap(EngineLanguage.packURL).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        return try call("language", "apply", [lang, text ?? NSNull(), showEnglish, englishOnly], as: LanguageState.self)
    }
}

/// Catalogue words (body parts, equipment, muscles) in the current language, for the chips,
/// tags and subtitles that show them on their own. Filled from the engine (library.js labels)
/// whenever the store applies a language; until then every word is its English self.
public enum Terms {
    private static let table = Mutex<[String: String]>([:])

    /// "barbell" → "Langhantel", "upper-back" → "Upper Back": translated, each word capitalised
    /// the way openGym shows these words.
    public static func label(_ key: String) -> String {
        (table.withLock { $0[key] } ?? key).capitalizedWords
    }

    static func replace(_ labels: [String: String]) {
        table.withLock { $0 = labels }
    }
}
