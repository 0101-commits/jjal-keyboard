import UIKit
import XCTest

/// 사용자가 폰에서 하는 순서를 시뮬레이터에서 그대로 따라 한다. 실행은 tools/uitest.sh 로 한다.
/// 사진 앱에 sample.gif 가 들어 있고, 시뮬레이터 말이 한국어여야 한다.
final class WholePathTests: XCTestCase {
    private let app = XCUIApplication()
    private let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")

    override func setUp() { continueAfterFailure = false }

    /// 이름 차례대로 돈다: 가져오기 → 키보드 켜기 → 입력과 복사 → iMessage
    func test1_ImportFromPhotos() {
        app.launch()
        app.buttons["움짤 가져오기"].firstMatch.tap()
        let photos = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info' OR label BEGINSWITH '사진' OR label BEGINSWITH 'Photo' OR label BEGINSWITH 'GIF'"))
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 40), app.debugDescription)
        sleep(2)
        let count = min(photos.count, 12)
        for i in 0..<count where photos.element(boundBy: i).isHittable { photos.element(boundBy: i).tap() }
        shot("1-사진 고르기")
        app.buttons.matching(NSPredicate(format: "label IN {'추가', 'Add'}")).firstMatch.tap()
        // 멈춘 사진은 까닭과 함께 빠지고 움짤만 들어온다.
        XCTAssertTrue(app.staticTexts["움짤 1개를 가져왔어요"].waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue(app.staticTexts["GIF 파일이 아니에요"].exists)
        app.buttons["퇴근"].firstMatch.tap()
        shot("2-태그 달기")
        app.buttons["완료"].firstMatch.tap()
        XCTAssertTrue(app.buttons["퇴근"].firstMatch.waitForExistence(timeout: 10))
        shot("3-보관함")
    }

    func test2_TurnOnKeyboard() {
        app.launch()
        app.buttons["설정"].firstMatch.tap()
        app.buttons["설정 열기"].firstMatch.tap()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 30))
        let row = settings.descendants(matching: .any).matching(NSPredicate(format: "label == '키보드'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30), settings.debugDescription)
        shot("4-설정")
        row.tap()
        turnOn("움짤 키보드")
        turnOn("전체 접근 허용")
        let allow = settings.alerts.buttons.matching(NSPredicate(format: "label IN {'허용', 'Allow'}")).firstMatch
        if allow.waitForExistence(timeout: 8) { allow.tap() }
        sleep(1)
        shot("5-키보드 켜짐")
    }

    func test3_TypeFindCopy() {
        app.launch()
        app.buttons["설정"].firstMatch.tap()
        let field = app.descendants(matching: .any)["trial"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        let toLetters = any("가나다")
        for _ in 0..<5 where !toLetters.waitForExistence(timeout: 4) {
            let next = app.buttons.matching(NSPredicate(format: "label IN {'다음 키보드', 'Next keyboard'}")).firstMatch
            if next.exists { next.tap() }
        }
        XCTAssertTrue(toLetters.exists, app.debugDescription)
        sleep(2)
        shot("6-키보드 열림")

        toLetters.tap()
        press("ㅇ", "ㅏ", "ㄴ", "ㅎ", "ㅇ", "ㅏ", "쌍자음", "ㅆ", "ㅇ", "ㅓ")
        shot("7-글자 입력")
        XCTAssertEqual(field.value as? String, "않았어")
        press("지우기", "지우기")
        XCTAssertEqual(field.value as? String, "않았")
        press("띄어쓰기", "ㅋ", "ㅋ")
        XCTAssertEqual(field.value as? String, "않았 ㅋㅋ")

        any("search").tap()
        press("ㅌ", "ㅗ", "ㅣ", "ㄱ", "ㅡ")
        shot("8-검색")
        XCTAssertEqual(field.value as? String, "않았 ㅋㅋ", "검색어가 입력창으로 들어가면 안 된다")
        press("ㄴ", "움짤 보기")
        let gif = app.cells["mine"].firstMatch
        XCTAssertTrue(gif.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertEqual(gif.label, "퇴근")
        gif.tap()
        XCTAssertTrue(app.staticTexts["입력창을 길게 눌러 붙여넣기"].waitForExistence(timeout: 10), app.debugDescription)
        shot("9-복사됨")
        // 내용을 읽으면 붙여넣기 허락 창이 뜨므로 종류만 본다.
        XCTAssertEqual(UIPasteboard.general.types, ["com.compuserve.gif"])

        sleep(3)
        app.buttons["닫기"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["키보드 사용 준비 완료"].waitForExistence(timeout: 10))
        shot("10-준비 완료")
    }

    func test4_InsertInMessages() {
        let talk = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")
        talk.launch()
        for name in ["계속", "Continue", "나중에", "Not Now"] {
            let b = talk.buttons[name].firstMatch
            if b.waitForExistence(timeout: 2) { b.tap() }
        }
        let room = talk.cells.firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 20), talk.debugDescription)
        shot("11-메시지 목록")
        room.tap()
        let plus = talk.buttons.matching(NSPredicate(format: "identifier == 'entryViewPlusButton' OR label IN {'추가', 'Add', '앱', 'Apps'}")).firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 20), talk.debugDescription)
        plus.tap()
        sleep(2)
        shot("12-앱 목록")
        let mine = talk.descendants(matching: .any).matching(NSPredicate(format: "label == '움짤'")).firstMatch
        if !mine.waitForExistence(timeout: 5) {
            let more = talk.descendants(matching: .any).matching(NSPredicate(format: "label IN {'더 보기', 'More'}")).firstMatch
            if more.exists { more.tap() } else { talk.swipeUp() }
        }
        XCTAssertTrue(mine.waitForExistence(timeout: 10), talk.debugDescription)
        mine.tap()
        let gif = talk.cells["mine"].firstMatch
        XCTAssertTrue(gif.waitForExistence(timeout: 30), talk.debugDescription)
        sleep(2)
        shot("13-iMessage 화면")
        gif.tap()
        sleep(3)
        shot("14-삽입")
    }

    // MARK: 도움

    private func any(_ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR identifier == %@", name, name)).firstMatch
    }

    private func press(_ names: String...) {
        for n in names {
            let e = any(n)
            XCTAssertTrue(e.waitForExistence(timeout: 5), n)
            e.tap()
        }
    }

    private func turnOn(_ name: String) {
        let s = settings.switches[name].firstMatch
        XCTAssertTrue(s.waitForExistence(timeout: 15), settings.debugDescription)
        if s.value as? String == "1" { return }
        s.tap()
        if settings.alerts.firstMatch.waitForExistence(timeout: 1) { return }
        if s.value as? String != "1" { s.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
