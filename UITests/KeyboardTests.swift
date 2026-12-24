import XCTest

/// 진짜 키보드 확장을 띄워 확인한다. 시뮬레이터에 키보드를 미리 더해 두어야 한다(tools/uitest.sh).
final class KeyboardTests: XCTestCase {
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func testRealKeyboard() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["설정"].tap()
        let field = app.descendants(matching: .any)["trial"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        // 다른 키보드가 먼저 뜨면 지구본으로 넘긴다.
        let key = app.descendants(matching: .any).matching(NSPredicate(format: "label == '가나다'")).firstMatch
        for _ in 0..<4 where !key.waitForExistence(timeout: 8) {
            let next = app.buttons.matching(NSPredicate(format: "label IN {'다음 키보드', 'Next keyboard'}")).firstMatch
            if next.exists { next.tap() }
        }
        shot("1-열림")
        XCTAssertTrue(key.exists, app.debugDescription)
        key.tap()
        for k in ["ㅇ", "ㅏ", "ㄴ", "ㅎ", "ㅇ", "ㅏ"] { press(app, k) }
        press(app, "쌍자음"); press(app, "ㅆ")
        for k in ["ㅇ", "ㅓ"] { press(app, k) }
        shot("2-입력")
        XCTAssertEqual(field.value as? String, "않았어")
        press(app, "지우기"); press(app, "지우기")
        XCTAssertEqual(field.value as? String, "않았")
        press(app, "움짤 보기")
        shot("3-움짤")
    }

    private func press(_ app: XCUIApplication, _ label: String) {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: 5), label)
        e.tap()
    }
}
