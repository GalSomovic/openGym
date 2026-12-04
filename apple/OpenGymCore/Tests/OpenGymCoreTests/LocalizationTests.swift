import Foundation
import Testing
@testable import OpenGymCore

/// The language packs reach the engine and its text comes back translated. Each test uses its own
/// engine, so the suites running alongside keep the shared one in English.
@Suite(.serialized) @MainActor
struct LocalizationTests {
    @Test func deviceLanguagesMapOntoTheEnginesLanguages() {
        #expect(EngineLanguage.match(["zh-Hans-US"]) == "zh")
        #expect(EngineLanguage.match(["zh-Hant-TW"]) == "zh")
        #expect(EngineLanguage.match(["pt-PT"]) == "pt")
        #expect(EngineLanguage.match(["pt-BR"]) == "pt-BR")
        #expect(EngineLanguage.match(["pt"]) == "pt-BR")
        #expect(EngineLanguage.match(["he-IL"]) == "he")
        #expect(EngineLanguage.match(["iw"]) == "he")
        #expect(EngineLanguage.match(["ja-JP"]) == "ja")
        #expect(EngineLanguage.match(["de-CH"]) == "de-CH")
        #expect(EngineLanguage.match(["de-AT"]) == "de")
        #expect(EngineLanguage.match(["en-US", "de-DE"]) == "en")
        #expect(EngineLanguage.match(["nb-NO", "uk-UA"]) == "uk")
        #expect(EngineLanguage.match(["nb-NO"]) == "en")
    }

    /// The languages the app ships (apple/core/gen-i18n.mjs SHIP_LANGS).
    @Test func everyShippedLanguageHasAPackFile() {
        for lang in ["fr", "he", "ru"] {
            #expect(EngineLanguage.packURL(lang) != nil, "\(lang)")
        }
    }

    @Test func theEngineLoadsAPackAndNamesComeBackTranslated() throws {
        let engine = Engine()
        let store = GymStore(storage: MemoryStorage(nil), engine: engine)
        #expect(store.exerciseDetail("0025")?.displayName == "Barbell Bench Press")

        store.applyLanguage(system: "he")
        #expect(store.language == LanguageState(lang: "he", rtl: true, locale: "he-IL"))
        let name = try #require(store.exerciseDetail("0025")?.displayName)
        #expect(name != "Barbell Bench Press")
        #expect(name.unicodeScalars.contains { (0x0590...0x05FF).contains($0.value) })
        let plank = try #require(store.exerciseDetail("gf-plank"))
        #expect(plank.st.joined().unicodeScalars.contains { (0x0590...0x05FF).contains($0.value) })
        #expect(store.catalogue().first { $0.id == "0025" }?.displayName == name)
        #expect(Terms.label("barbell") != "Barbell")

        store.applyLanguage(system: "fr")
        #expect(store.language.lang == "fr")
        #expect(store.labels()["barbell"]?.lowercased() == "barre")

        store.applyLanguage(system: "en")
        #expect(store.exerciseDetail("0025")?.displayName == "Barbell Bench Press")
        #expect(Terms.label("barbell") == "Barbell")
    }

    /// Profiles saved before GymFree was translated (or openGym backups) carry `lang: "en"`; the
    /// engine still follows the app's language.
    @Test func anOldProfileFollowsTheAppLanguage() throws {
        let engine = Engine()
        let store = GymStore(storage: MemoryStorage(#"{"lang": "en"}"#), engine: engine)
        store.applyLanguage(system: "he")
        #expect(store.language.lang == "he")
        store.applyLanguage(system: "en")
        #expect(store.language.lang == "en")
    }
}
