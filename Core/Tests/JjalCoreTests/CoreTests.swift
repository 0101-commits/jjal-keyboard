import CoreGraphics
import XCTest
@testable import JjalCore

final class HangulTests: XCTestCase {
    func typed(_ keys: String) -> String {
        var c = Composer(), field = ""
        for k in keys { apply(c.type(k), &field) }
        XCTAssertEqual(field, c.text)
        return field
    }
    func apply(_ e: TextEdit, _ s: inout String) { s.removeLast(e.delete); s += e.insert }

    func testWords() {
        XCTAssertEqual(typed("ㅇㅏㄴㅎㅇㅏㅆㅇㅓ"), "않았어")
        XCTAssertEqual(typed("ㅇㅣㄹㄱㅇㅓㅆㅇㅓ"), "읽었어")
        XCTAssertEqual(typed("ㄲㅜㅔㄸㅜㄹㅎㄷㅏ"), "꿰뚫다")
        XCTAssertEqual(typed("ㅌㅗㅣㄱㅡㄴ"), "퇴근")
        XCTAssertEqual(typed("ㅇㅓㅂㅅㅇㅓ"), "없어")
        XCTAssertEqual(typed("ㅇㅓㅂㅅㅣ"), "업시")
        XCTAssertEqual(typed("ㅇㅏㄴㅈㅏ"), "안자")
        XCTAssertEqual(typed("ㅇㅡㅣㅅㅏ"), "의사")
        XCTAssertEqual(typed("ㅋㅋㅋ"), "ㅋㅋㅋ")
        XCTAssertEqual(typed("ㅠㅠ"), "ㅠㅠ")
        XCTAssertEqual(typed("ㅏㄴㅏ"), "ㅏ나")
        XCTAssertEqual(typed("ㅇㅏㅃㅏ"), "아빠")
        XCTAssertEqual(typed("ㅇㅣㅆㅏ"), "이싸")
    }

    func testDeleteOneJamoAtATime() {
        var c = Composer(), s = ""
        for k in "ㅇㅣㄹㄱㅇㅓ" { apply(c.type(k), &s) }
        var steps: [String] = []
        while let e = c.deleteLast() { apply(e, &s); steps.append(s) }
        XCTAssertEqual(steps, ["읽ㅇ", "읽", "일", "이", "ㅇ", ""])
    }

    /// 모든 글자를 풀었다가 다시 조합하면 그대로여야 한다.
    func testEverySyllable() {
        for u in UInt32(0xAC00)...0xD7A3 {
            let s = String(Character(Unicode.Scalar(u)!))
            XCTAssertEqual(Hangul.compose(Array(Hangul.keys(s))), s)
        }
    }
}

final class LibraryTests: XCTestCase {
    var root: URL!
    override func setUp() { root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func gif(_ frames: Int, _ size: Int = 300, shade: CGFloat = 0.5) -> Data {
        Gif.encode((0..<frames).map { i in
            let c = CGContext(data: nil, width: size, height: size / 2, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.setFillColor(red: shade, green: 0.2, blue: 0.8, alpha: 1)
            c.fill(CGRect(x: i * 3, y: 0, width: 40, height: 40))
            return (c.makeImage()!, 0.05)
        })!
    }

    func testAddFindUse() throws {
        let app = LibraryStore(root: root, writer: .app), kb = LibraryStore(root: root, writer: .keyboard)
        let a = try app.add(gif(40), tags: ["#퇴근", "퇴근 ", "신남"])
        let b = try app.add(gif(3, shade: 0.9), tags: ["미안"])
        XCTAssertEqual(a.tags, ["퇴근", "신남"])
        XCTAssertEqual(try kb.items().map(\.id), [b.id, a.id])
        for q in ["퇴근", "퇴그", "퇴", "ㅌ"] { XCTAssertEqual(LibraryStore.filter(try kb.items(), q).map(\.id), [a.id], q) }
        XCTAssertTrue(LibraryStore.filter(try kb.items(), "축하").isEmpty)
        kb.recordUse(item: a.id, tag: "퇴근")
        XCTAssertEqual(try app.items().first?.id, a.id)
        XCTAssertEqual(app.topTags(try app.items()).first, "퇴근")
        let small = try XCTUnwrap(Gif.info(Data(contentsOf: kb.preview(a.id))))
        XCTAssertEqual(small, .init(width: 200, height: 100, frames: 20))
        try app.setTags(a.id, ["야근"])
        XCTAssertEqual(LibraryStore.filter(try kb.items(), "야근").count, 1)
        try app.remove(a.id)
        XCTAssertEqual(try kb.items().map(\.id), [b.id])
        XCTAssertFalse(FileManager.default.fileExists(atPath: app.original(a.id).path))
    }

    func testRefuses() throws {
        let s = LibraryStore(root: root, writer: .app)
        func fails(_ d: Data, _ e: ImportError) { XCTAssertThrowsError(try s.add(d)) { XCTAssertEqual($0 as? ImportError, e) } }
        fails(gif(1), .still)
        fails(Data("x".utf8), .notGif)
        let g = gif(2)
        try s.add(g)
        fails(g, .duplicate)
    }

    /// 설정 파일에는 KLIPY 키가 있다. 두 번째 저장은 파일을 새로 만드니 그때도 표시가 남아야 한다.
    func testKeyStaysOutOfPhoneBackups() throws {
        let s = LibraryStore(root: root, writer: .app)
        func leftOut(_ name: String) throws -> Bool? {
            try URL(fileURLWithPath: root.appendingPathComponent(name).path).resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
        }
        for key in ["k1", "k2"] {
            var a = AppSettings()
            a.klipyKey = key
            try s.save(a)
            XCTAssertEqual(try leftOut("settings.json"), true)
            XCTAssertEqual(s.settings.klipyKey, key)
        }
        // 다른 파일은 그대로 백업한다
        try s.add(gif(2))
        XCTAssertEqual(try leftOut("library.json"), false)
    }

    func testDefaultTagsAndBrokenFile() throws {
        let s = LibraryStore(root: root, writer: .app)
        XCTAssertEqual(s.topTags([]), LibraryStore.defaultTags)
        try s.add(gif(2), tags: ["신남"])
        XCTAssertEqual(s.topTags(try s.items()), ["신남", "퇴근", "축하", "미안", "고마워"])
        try Data("깨짐".utf8).write(to: root.appendingPathComponent("library.json"))
        XCTAssertThrowsError(try s.items())
        XCTAssertThrowsError(try s.add(gif(3)))
    }
}

final class OutsideTests: XCTestCase {
    func testGroupFromProfile() {
        var d = Data([0x30, 0x82, 0xff, 0x00])
        d += Data("""
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Entitlements</key><dict>\
        <key>com.apple.security.application-groups</key><array><string>group.com.ecom0101.jjal.box.ABCDE12345</string></array>\
        </dict></dict></plist>
        """.utf8)
        d += Data([0x00, 0xfe])
        XCTAssertEqual(Box.groups(inProfile: d), ["group.com.ecom0101.jjal.box.ABCDE12345"])
        XCTAssertEqual(Box.groups(inProfile: Data([1, 2, 3])), [])
    }

    func testKlipy() throws {
        let json = #"""
        {"result":true,"data":{"current_page":1,"per_page":24,"has_next":true,"meta":{},"data":[
         {"id":2,"slug":"b","title":"B","type":"gif","file":{"hd":{"gif":{"url":"https://s/hd.gif","width":1,"height":1,"size":1}},"md":{"gif":{"url":"https://s/md.gif"}},"sm":{"gif":{"url":"https://s/sm.gif"}}}},
         {"type":"ad","content":"<div>","width":1,"height":1},
         {"id":1,"slug":"a","type":"gif","file":{"xs":{"gif":{"url":"https://s/xs.gif"}},"hd":{"gif":{"url":"https://s/h.gif"}}}}]}}
        """#
        let r = try Klipy.parse(Data(json.utf8), status: 200)
        XCTAssertEqual(r.map(\.id), ["b", "a"])
        XCTAssertEqual(r[0].preview.absoluteString, "https://s/sm.gif")
        XCTAssertEqual(r[0].full.absoluteString, "https://s/md.gif")
        XCTAssertEqual(r[1].full.absoluteString, "https://s/h.gif")
        let bad = Data(#"{"result":false,"errors":{"message":["The provided API key is invalid."]}}"#.utf8)
        XCTAssertThrowsError(try Klipy.parse(bad, status: 404)) { XCTAssertEqual($0 as? KlipyError, .badKey) }
        XCTAssertThrowsError(try Klipy.parse(Data(), status: 429)) { XCTAssertEqual($0 as? KlipyError, .limit) }
        XCTAssertNil(Klipy(key: "a/b?").searchURL("퇴근"))
        XCTAssertEqual(Klipy(key: "k1").searchURL("퇴근")?.path, "/api/v1/k1/gifs/search")
    }

    /// 폰 안의 파일이나 암호화하지 않은 주소가 섞여 오면 버린다.
    func testKlipyTakesOnlyWebAddresses() throws {
        func found(_ small: String, _ full: String) throws -> Int {
            let json = #"{"result":true,"data":{"data":[{"slug":"a","file":{"sm":{"gif":{"url":"\#(small)"}},"md":{"gif":{"url":"\#(full)"}}}}]}}"#
            return try Klipy.parse(Data(json.utf8), status: 200).count
        }
        XCTAssertEqual(try found("https://s/a.gif", "HTTPS://s/b.gif"), 1)
        for bad in ["file:///private/var/mobile/secret.gif", "http://s/a.gif", "data:image/gif;base64,R0lG", "a.gif", "https:///a.gif"] {
            XCTAssertEqual(try found(bad, "https://s/b.gif"), 0, bad)
            XCTAssertEqual(try found("https://s/a.gif", bad), 0, bad)
        }
    }

    func testKlipyFileStopsAtTheLimit() async throws {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [StubServer.self]
        let session = URLSession(configuration: c)
        let url = URL(string: "https://s/a.gif")!
        func get(_ status: Int, _ headers: [String: String], _ count: Int, from: URL? = nil, limit: Int = 100) async -> Int? {
            StubServer.reply = (status, headers, Data((0..<count).map { UInt8(truncatingIfNeeded: $0) }))
            let d = try? await Klipy.file(from ?? url, limit: limit, session: session)
            if let d { XCTAssertEqual(d, StubServer.reply.body) }
            return d?.count
        }
        var got = await get(200, ["Content-Length": "100"], 100)
        XCTAssertEqual(got, 100)
        got = await get(200, [:], 100)
        XCTAssertEqual(got, 100)
        got = await get(200, ["Content-Length": "101"], 101)
        XCTAssertNil(got, "크기를 알려 준 큰 파일")
        got = await get(200, [:], 101)
        XCTAssertNil(got, "크기를 알려 주지 않은 큰 파일")
        got = await get(200, [:], 200_000, limit: 200_000)
        XCTAssertEqual(got, 200_000)
        got = await get(200, [:], 200_001, limit: 200_000)
        XCTAssertNil(got, "조금 넘는 파일")
        got = await get(404, [:], 10)
        XCTAssertNil(got, "없는 파일")
        got = await get(200, [:], 10, from: URL(string: "file:///etc/hosts")!)
        XCTAssertNil(got, "폰 안의 파일")
    }
}

/// 정해 둔 답을 돌려주는 가짜 서버
final class StubServer: URLProtocol {
    static var reply: (status: Int, headers: [String: String], body: Data) = (200, [:], Data())
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let r = Self.reply
        let head = HTTPURLResponse(url: request.url!, statusCode: r.status, httpVersion: "HTTP/1.1", headerFields: r.headers)!
        client?.urlProtocol(self, didReceive: head, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: r.body)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
