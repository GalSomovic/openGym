import XCTest

/// Launch arguments every test starts with. The tests find elements by their English labels, so
/// the app runs in English whatever the simulator's language (a test can still set the region).
enum Launch {
    static let english = ["-AppleLanguages", "(en)"]
    static let englishUS = english + ["-AppleLocale", "en_US"]
}
