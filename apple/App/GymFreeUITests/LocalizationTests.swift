import XCTest

/// The app in French, Russian and Hebrew (right to left): translated labels on Today, Plan and
/// Settings, a plural form, and the mirrored tab bar.
final class LocalizationTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(language: String, locale: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                               "-GFReset", "YES", "-GFStarter", "full-body"]
        app.launch()
        return app
    }

    /// The settings row (a button) whose label starts with `prefix`: rows combine their title and
    /// value ("Weight unit, kg"), and the bare title text inside is not hittable.
    private func element(_ app: XCUIApplication, startingWith prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 10) {
        for _ in 0..<swipes where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func testFrench() {
        let app = launch(language: "fr", locale: "fr_FR")
        // Today
        XCTAssertTrue(app.tabBars.buttons["Aujourd’hui"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars["Commencer l’entraînement"].waitForExistence(timeout: 5))
        let freestyle = app.buttons["Entraînement libre (à composer au fil de l’eau)"]
        reveal(freestyle, in: app)
        XCTAssertTrue(freestyle.exists)
        shot(app, "fr-today")

        // Plan: the routine's exercise count in the plural, the week's total.
        app.tabBars.buttons["Plan"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "routine.summary").firstMatch
        reveal(row, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("exercices"), row.label)
        let total = app.staticTexts["week.total"]
        reveal(total, in: app)
        XCTAssertTrue(total.label.contains("3 séances"), total.label)
        shot(app, "fr-plan")

        // Settings
        app.tabBars.buttons["Réglages"].tap()
        XCTAssertTrue(app.navigationBars["Réglages"].waitForExistence(timeout: 5))
        let unit = element(app, startingWith: "Unité de poids")
        reveal(unit, in: app)
        XCTAssertTrue(unit.exists)
        let rest = element(app, startingWith: "Minuteur de repos")
        reveal(rest, in: app)
        XCTAssertTrue(rest.exists)
        shot(app, "fr-settings")
    }

    func testRussian() {
        let app = launch(language: "ru", locale: "ru_RU")
        // Today
        XCTAssertTrue(app.tabBars.buttons["Сегодня"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars["Начать тренировку"].waitForExistence(timeout: 5))
        let freestyle = app.buttons["Свободная тренировка (выбор по ходу)"]
        reveal(freestyle, in: app)
        XCTAssertTrue(freestyle.exists)
        shot(app, "ru-today")

        // Plan: the routine's exercise count in the plural, the week's total.
        app.tabBars.buttons["План"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "routine.summary").firstMatch
        reveal(row, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("упражнени"), row.label)
        let total = app.staticTexts["week.total"]
        reveal(total, in: app)
        XCTAssertTrue(total.label.contains("3 занятия"), total.label)
        shot(app, "ru-plan")

        // Settings
        app.tabBars.buttons["Настройки"].tap()
        XCTAssertTrue(app.navigationBars["Настройки"].waitForExistence(timeout: 5))
        let unit = element(app, startingWith: "Единица веса")
        reveal(unit, in: app)
        XCTAssertTrue(unit.exists)
        let rest = element(app, startingWith: "Таймер отдыха")
        reveal(rest, in: app)
        XCTAssertTrue(rest.exists)
        shot(app, "ru-settings")
    }

    func testHebrewRightToLeft() {
        let app = launch(language: "he", locale: "he_IL")
        let today = app.tabBars.buttons["היום"]
        XCTAssertTrue(today.waitForExistence(timeout: 10))
        let settings = app.tabBars.buttons["הגדרות"]
        XCTAssertTrue(settings.exists)
        // Right to left: the first tab sits at the right-hand end of the bar.
        XCTAssertGreaterThan(today.frame.midX, settings.frame.midX)
        XCTAssertTrue(app.navigationBars["התחלת אימון"].waitForExistence(timeout: 5))
        shot(app, "he-today")

        app.tabBars.buttons["תוכנית"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "routine.summary").firstMatch
        reveal(row, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("תרגילים"), row.label)
        let total = app.staticTexts["week.total"]
        reveal(total, in: app)
        XCTAssertTrue(total.label.contains("3 אימונים"), total.label)
        shot(app, "he-plan")

        settings.tap()
        XCTAssertTrue(app.navigationBars["הגדרות"].waitForExistence(timeout: 5))
        let unit = element(app, startingWith: "יחידת משקל")
        reveal(unit, in: app)
        XCTAssertTrue(unit.exists)
        // Row labels start at the right edge in a right-to-left list.
        XCTAssertGreaterThan(unit.frame.midX, app.frame.midX - 1)
        shot(app, "he-settings")
    }
}
