import XCTest

/// Launch arguments every test starts with. The tests find elements by their English labels, so
/// the app runs in English whatever the simulator's language (a test can still set the region).
enum Launch {
    static let english = ["-AppleLanguages", "(en)"]
    static let englishUS = english + ["-AppleLocale", "en_US"]
}

extension XCUIApplication {
    /// The running workout lists its exercises; a row opens the exercise with its sets.
    func openExercise(_ unit: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        let row = buttons["workout.unit.\(unit)"]
        XCTAssertTrue(row.waitForExistence(timeout: 6), "the workout lists its exercises", file: file, line: line)
        row.tap()
    }

    /// From an exercise back to the workout's list (where Finish is).
    func backToWorkout() {
        navigationBars.buttons.element(boundBy: 0).tap()
    }
}
