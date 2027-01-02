import UIKit
import XCTest

/// 사용자가 폰에서 하는 순서를 시뮬레이터에서 그대로 따라 한다. 실행은 tools/uitest.sh 로 한다.
/// 사진 앱에 sample.gif 가 들어 있고, 시뮬레이터 말이 한국어여야 한다.
/// 걸음마다 화면(png)과 화면 구성(txt)을 남긴다. 맥이 없어도 어디서 막혔는지 보기 위한 것이다.
final class WholePathTests: XCTestCase {
    private let app = XCUIApplication()
    private let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    private let talk = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")
    /// 지금 앞에 있는 앱. 화면 구성을 남길 때 쓴다.
    private var now: XCUIApplication?
    private var failures = 0

    /// 한 곳이 막혀도 끝까지 가 본다. 한 번 돌 때 막힌 곳을 모두 본다.
    override func setUp() { continueAfterFailure = true }

    override func record(_ issue: XCTIssue) {
        failures += 1
        if failures <= 3 { shot("실패\(failures) \(name.filter { $0.isLetter || $0.isNumber })") }
        super.record(issue)
    }

    /// 움짤은 한 줄에 셋씩 화면 안에 다 들어오고, 여섯 개를 하나씩 모두 고를 수 있다. 견본 화면이라 사진 앱이 없어도 된다.
    func test0_PickEveryGif() {
        app.launchArguments = ["-demo", "YES", "-screen", "kb-gifs"]
        start(app)
        let gifs = app.cells.matching(identifier: "mine")
        XCTAssertTrue(gifs.element(boundBy: 5).waitForExistence(timeout: 40))
        sleep(2)
        shot("0-0 움짤 세 칸")
        let screen = app.windows.firstMatch.frame
        let frames = (0..<6).map { gifs.element(boundBy: $0).frame }
        for (i, f) in frames.enumerated() {
            XCTAssertTrue(screen.minX <= f.minX && f.maxX <= screen.maxX, "\(i + 1)번째 움짤이 화면 밖에 있다: \(f)")
        }
        XCTAssertEqual(Set(frames.map { Int($0.minX) }).count, 3, "한 줄에 세 칸이어야 한다: \(frames)")
        let typed = app.staticTexts["typed"].firstMatch
        var names: [String] = []
        for i in 0..<6 {
            let g = gifs.element(boundBy: i)
            XCTAssertTrue(g.isHittable, "\(i + 1)번째 움짤을 누를 수 없다")
            names.append(g.label)
            g.tap()
            let picked = expectation(for: NSPredicate(format: "label == %@", names.joined(separator: " / ")), evaluatedWith: typed)
            wait(for: [picked], timeout: 10)
        }
        shot("0-1 여섯째까지 고름")
    }

    /// 지구본은 움짤판과 글자판에서 같은 자리(왼쪽에서 둘째)에 있다. 판을 바꿔도 손가락이 찾아가지 않게.
    func test0_GlobeStaysInPlace() {
        app.launchArguments = ["-demo", "YES", "-screen", "kb-gifs"]
        start(app)
        let globe = any("다음 키보드")
        XCTAssertTrue(globe.waitForExistence(timeout: 40))
        sleep(1)
        let onGifs = globe.frame
        XCTAssertGreaterThan(onGifs.minX, any("가나다").frame.minX, "지구본이 첫째 자리에 있다: \(onGifs)")
        any("가나다").tap()
        XCTAssertTrue(any("움짤 보기").waitForExistence(timeout: 10))
        sleep(1)
        let onLetters = globe.frame
        XCTAssertEqual(onGifs.minX, onLetters.minX, accuracy: 1, "판마다 지구본 자리가 다르다: \(onGifs) \(onLetters)")
        XCTAssertEqual(onGifs.width, onLetters.width, accuracy: 1)
        shot("0-2 지구본 자리")
    }

    /// 제안 태그는 누르면 붙고 골라진 모습이 되며, 다시 누르면 빠진다. 줄에서 사라지지 않는다.
    func test0_SuggestedTagToggles() {
        app.launchArguments = ["-demo", "YES", "-screen", "detail"]
        start(app)
        let tag = app.buttons["suggested-미안"].firstMatch
        XCTAssertTrue(tag.waitForExistence(timeout: 40))
        sleep(1)
        XCTAssertFalse(tag.isSelected, "붙이기 전인데 골라진 모습이다")
        tag.tap()
        let minus = app.buttons["미안 태그 빼기"].firstMatch
        XCTAssertTrue(minus.waitForExistence(timeout: 10), "누른 태그가 목록에 붙지 않았다")
        XCTAssertTrue(tag.isSelected, "붙인 뒤에도 골라진 모습이 아니다")
        shot("0-3 제안 태그 붙임")
        tag.tap()
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: minus)], timeout: 10)
        XCTAssertFalse(tag.isSelected)
    }

    /// 이름 차례대로 돈다: 가져오기 → 키보드 켜기 → 입력과 복사 → iMessage
    func test1_ImportFromPhotos() {
        start(app)
        shot("0-첫 화면")
        app.buttons["움짤 가져오기"].firstMatch.tap()
        let photos = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info' OR label BEGINSWITH '사진' OR label BEGINSWITH 'Photo' OR label BEGINSWITH 'GIF'"))
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 40))
        sleep(2)
        let count = min(photos.count, 12)
        for i in 0..<count where photos.element(boundBy: i).isHittable { photos.element(boundBy: i).tap() }
        shot("1-사진 고르기")
        one(of: app.buttons, "추가", "Add", "완료", "Done").tap()
        // 멈춘 사진은 이유와 함께 빠지고 움짤만 들어온다.
        XCTAssertTrue(app.staticTexts["움짤 1개를 가져왔어요"].waitForExistence(timeout: 60))
        XCTAssertTrue(app.staticTexts["GIF 파일이 아니에요"].exists)
        app.buttons["퇴근"].firstMatch.tap()
        shot("2-태그 달기")
        app.buttons["완료"].firstMatch.tap()
        XCTAssertTrue(app.buttons["퇴근"].firstMatch.waitForExistence(timeout: 10))
        shot("3-보관함")
    }

    func test2_TurnOnKeyboard() {
        start(app)
        app.buttons["설정"].firstMatch.tap()
        app.buttons["설정 열기"].firstMatch.tap()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 30))
        now = settings
        let row = one(of: settings.descendants(matching: .any), "키보드")
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        shot("4-설정")
        row.tap()
        sleep(2)
        shot("5-0 키보드 설정")
        turnOn("움짤 키보드")
        turnOn("전체 접근 허용")
        let allow = one(of: settings.alerts.buttons, "허용", "Allow")
        if allow.waitForExistence(timeout: 8) { shot("5-1 허용 창"); allow.tap() }
        sleep(1)
        shot("5-키보드 켜짐")
    }

    func test3_TypeFindCopy() {
        start(app)
        app.buttons["설정"].firstMatch.tap()
        let field = app.descendants(matching: .any)["trial"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        let toLetters = any("가나다")
        for n in 1...6 where !toLetters.waitForExistence(timeout: 4) {
            shot("6-0 키보드 넘기기 \(n)")
            // 아이폰 자판을 처음 열면 안내가 덮고 있다.
            let tip = one(of: app.buttons, "계속", "Continue")
            if tip.exists { tip.tap() }
            let next = one(of: app.buttons, "다음 키보드", "Next keyboard")
            if next.exists { next.tap() }
        }
        XCTAssertTrue(toLetters.exists)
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
        XCTAssertTrue(gif.waitForExistence(timeout: 10))
        XCTAssertEqual(gif.label, "퇴근")
        gif.tap()
        XCTAssertTrue(app.staticTexts["입력창을 길게 눌러 붙여넣기"].waitForExistence(timeout: 10))
        shot("9-복사됨")

        // 내용을 읽으면 붙여넣기 허락 창이 뜨므로 종류만 본다. 뒤에 있는 앱에는 빈 목록이 와서, 비어 있으면 앞으로 불러 다시 본다.
        var kinds = UIPasteboard.general.types
        if kinds.isEmpty {
            XCUIApplication(bundleIdentifier: Bundle.main.bundleIdentifier ?? "").activate()
            sleep(2)
            kinds = UIPasteboard.general.types
            app.activate()
        }
        XCTAssertEqual(kinds, ["com.compuserve.gif"])

        sleep(3)
        app.buttons["닫기"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["키보드 사용 준비 완료"].waitForExistence(timeout: 10))
        shot("10-준비 완료")
    }

    func test4_InsertInMessages() {
        start(talk)
        for name in ["계속", "Continue", "나중에", "Not Now"] {
            let b = talk.buttons[name].firstMatch
            if b.waitForExistence(timeout: 2) { b.tap() }
        }
        let room = talk.cells.firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 20))
        shot("11-메시지 목록")
        room.tap()
        let plus = talk.buttons.matching(NSPredicate(format: "identifier == 'entryViewPlusButton' OR label IN {'추가', 'Add', '앱', 'Apps'}")).firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 20))
        plus.tap()
        sleep(2)
        shot("12-앱 목록")
        let mine = talk.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '움짤'")).firstMatch
        if !mine.waitForExistence(timeout: 5) {
            let more = one(of: talk.descendants(matching: .any), "더 보기", "More")
            if more.exists { more.tap() } else { talk.swipeUp() }
            sleep(2)
            shot("12-1 앱 목록 더 보기")
        }
        XCTAssertTrue(mine.waitForExistence(timeout: 10))
        mine.tap()
        let gif = talk.cells["mine"].firstMatch
        XCTAssertTrue(gif.waitForExistence(timeout: 30))
        sleep(2)
        shot("13-iMessage 화면")
        gif.tap()
        sleep(3)
        shot("14-삽입")
    }

    // MARK: 도움

    private func start(_ a: XCUIApplication) {
        now = a
        a.launch()
    }

    private func one(of q: XCUIElementQuery, _ labels: String...) -> XCUIElement {
        q.matching(NSPredicate(format: "label IN {" + labels.map { "'\($0)'" }.joined(separator: ", ") + "}")).firstMatch
    }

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
        XCTAssertTrue(s.waitForExistence(timeout: 15), name)
        if s.value as? String == "1" { return }
        s.tap()
        if settings.alerts.firstMatch.waitForExistence(timeout: 1) { return }
        if s.value as? String != "1" { s.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
    }

    private func shot(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        let tree = XCTAttachment(string: now?.debugDescription ?? "")
        for a in [picture, tree] {
            a.name = name
            a.lifetime = .keepAlways
            add(a)
        }
    }
}
