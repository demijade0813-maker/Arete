import XCTest

final class AreteUITests: XCTestCase {
    func testCreateHabitAndRecordItsActualOutcome() {
        let app = XCUIApplication()
        app.launchArguments = ["-AreteUITest", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        let skip = app.buttons["onboard.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8))
        skip.tap()
        XCTAssertTrue(app.navigationBars["晨间规划"].waitForExistence(timeout: 5))
        app.tabBars.buttons["习惯"].tap()
        app.buttons["新建习惯"].tap()
        let field = app.textFields["习惯名称"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        field.tap(); field.typeText("Walk")
        let save = app.buttons["保存习惯"]
        for _ in 0..<4 where !save.isHittable { app.swipeUp() }
        save.tap()
        XCTAssertTrue(app.staticTexts["Walk"].waitForExistence(timeout: 4))
        let state = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "今日记录")).firstMatch
        state.tap(); app.buttons["已完成"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@ OR value == %@", "已完成", "已完成")).firstMatch.exists)
    }
    func testFirstLaunchPlanningAndFiveTabs() {
        let app = XCUIApplication()
        app.launchArguments = ["-AreteUITest", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        let skip = app.buttons["onboard.skip"]
        XCTAssertTrue(app.navigationBars["Arete · 日臻"].waitForExistence(timeout: 6))
        for _ in 0..<8 where !skip.isHittable { app.swipeUp() }
        XCTAssertTrue(skip.waitForExistence(timeout: 6)); skip.tap()
        XCTAssertTrue(app.navigationBars["晨间规划"].waitForExistence(timeout: 6))
        let confirm = app.buttons["plan.confirm"]
        for _ in 0..<5 where !confirm.isHittable { app.swipeUp() }
        confirm.tap()
        XCTAssertTrue(app.navigationBars["Arete｜日臻"].waitForExistence(timeout: 4))
        for name in ["日程","AI 伙伴","习惯","档案","今日"] {
            let tab = app.tabBars.buttons[name]; XCTAssertTrue(tab.exists); tab.tap(); XCTAssertTrue(tab.isSelected)
        }
        XCTAssertTrue(app.staticTexts["现在有一段留白"].exists)
    }
}
