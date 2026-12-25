import XCTest

final class ShnayimUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func launch(reset: Bool = true, guide: Bool = false, date: String = "2026-12-23") {
        app.launchEnvironment = ["UITEST_DATE": date, "UITEST_RESET": reset ? "1" : "0"]
        app.launchArguments = guide ? [] : ["-seenGuide", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func text(_ part: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func press(_ button: XCUIElement, _ name: String) {
        XCTAssertTrue(button.waitForExistence(timeout: 15), "missing \(name)")
        for _ in 0..<6 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func press(_ label: String) { press(app.buttons[label].firstMatch, label) }

    private func press(containing part: String) {
        press(app.buttons.containing(NSPredicate(format: "label CONTAINS %@", part)).firstMatch, part)
    }

    /// שלוש הקשות לפסוק, ואז מחכים שיעבור לפסוק הבא
    private func readVerse(_ next: Int) {
        press("קראתי מקרא, פעם ראשונה")
        press("קראתי מקרא, פעם שנייה")
        press("קראתי תרגום")
        XCTAssertTrue(text("\(next) מתוך").waitForExistence(timeout: 10), "did not advance to \(next)")
    }

    func testGuide() {
        launch(guide: true)
        XCTAssertTrue(text("הפרשה על מדף").waitForExistence(timeout: 20))
        audit("0-guide")
        press("הבא")
        press("הבא")
        press("למדף")
        XCTAssertTrue(text("פרשת ויחי").waitForExistence(timeout: 10))
    }

    func testReadingFlowKeepsProgressAndSeals() {
        launch()
        XCTAssertTrue(text("פרשת ויחי").waitForExistence(timeout: 20))
        for i in 0..<7 { XCTAssertTrue(app.buttons["spine-\(i)"].isHittable, "spine \(i) off screen") }
        audit("1-shelf")
        press(app.buttons["continue"], "continue")
        XCTAssertTrue(app.staticTexts["mikra"].waitForExistence(timeout: 10))
        audit("2-reader")
        press("קראתי מקרא, פעם ראשונה")
        shot("3-one-dot")
        press("קראתי מקרא, פעם שנייה")
        press("קראתי תרגום")
        XCTAssertTrue(text("2 מתוך").waitForExistence(timeout: 10))
        readVerse(3)

        // נשמר גם אחרי סגירה
        app.terminate()
        launch(reset: false)
        XCTAssertTrue(text("2 מתוך 85").waitForExistence(timeout: 20))
        shot("4-shelf-progress")

        // עלייה שלמה: שלוש הקשות וחותמת
        press(app.buttons["continue"], "continue")
        press(app.segmentedControls.buttons["עלייה שלמה"], "whole")
        press("קראתי מקרא, פעם ראשונה")
        press("קראתי מקרא, פעם שנייה")
        sleep(1)
        shot("5-whole-targum")
        press("קראתי תרגום")
        XCTAssertTrue(text("נחתמה").waitForExistence(timeout: 10))
        sleep(1)
        audit("6-sealed")
        press("חזרה למדף")
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "נחתמה")).firstMatch.waitForExistence(timeout: 10))
        audit("7-shelf-sealed")
    }

    func testOtherParashaAboutAndReminder() {
        launch()
        press(containing: "כל הפרשות")
        XCTAssertTrue(text("בראשית").waitForExistence(timeout: 10))
        audit("8-list")
        press(app.buttons["reading-noach"], "noach")
        XCTAssertTrue(text("פרשת נח").waitForExistence(timeout: 10))
        press(containing: "חזרה לפרשת השבוע")
        XCTAssertTrue(text("פרשת ויחי").waitForExistence(timeout: 10))
        press(containing: "תזכורת לפי יום")
        XCTAssertTrue(app.switches["תזכורת יומית"].waitForExistence(timeout: 10))
        audit("9-reminder")
        press("סגור")
        press("אודות ומקורות")
        XCTAssertTrue(text("מקורות הטקסט").waitForExistence(timeout: 10))
        audit("10-about")
    }

    func testCombinedParasha() {
        launch(date: "2026-03-10")
        XCTAssertTrue(text("ויקהל").waitForExistence(timeout: 20))
        shot("11-combined")
    }
}
