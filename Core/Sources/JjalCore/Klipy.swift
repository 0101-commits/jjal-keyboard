import Foundation

public struct KlipyGif: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let preview: URL
    public let full: URL
    public init(id: String, title: String, preview: URL, full: URL) {
        (self.id, self.title, self.preview, self.full) = (id, title, preview, full)
    }
}

public enum KlipyError: Error, Equatable, LocalizedError {
    case badKey, limit, offline, server
    public var errorDescription: String? {
        switch self {
        case .badKey: "KLIPY 키가 맞지 않아요. 앱 설정에서 확인해 주세요"
        case .limit: "검색 횟수를 다 썼어요. 잠시 뒤 다시 찾아 주세요"
        case .offline: "인터넷에 연결되지 않았어요"
        case .server: "KLIPY가 응답하지 않아요"
        }
    }
}

/// KLIPY 검색. 받은 순서를 그대로 쓰고 파일이나 결과를 저장하지 않는다(이용 조건).
public struct Klipy {
    /// 저장 공간을 쓰지 않는 연결
    public static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.httpCookieStorage = nil
        c.timeoutIntervalForRequest = 15
        return URLSession(configuration: c)
    }()

    let key: String
    public init(key: String) { self.key = key }

    public func searchURL(_ query: String, page: Int = 1) -> URL? {
        guard !key.isEmpty, key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        var c = URLComponents(string: "https://api.klipy.com/api/v1/\(key)/gifs/search")
        c?.queryItems = [
            .init(name: "q", value: query), .init(name: "page", value: "\(page)"), .init(name: "per_page", value: "24"),
            .init(name: "locale", value: "kr"), .init(name: "content_filter", value: "medium"),
            .init(name: "format_filter", value: "gif"),
        ]
        return c?.url
    }

    public func search(_ query: String) async throws -> [KlipyGif] {
        guard let url = searchURL(query) else { throw KlipyError.badKey }
        let data: Data, res: URLResponse
        do { (data, res) = try await Self.session.data(from: url) } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw KlipyError.offline
        }
        return try Self.parse(data, status: (res as? HTTPURLResponse)?.statusCode ?? 0)
    }

    public static func parse(_ data: Data, status: Int) throws -> [KlipyGif] {
        struct Reply: Decodable {
            struct Page: Decodable { let data: [Lossy] }
            let result: Bool
            let data: Page?
        }
        /// 광고처럼 모양이 다른 칸은 건너뛴다.
        struct Lossy: Decodable {
            let item: Item?
            init(from d: Decoder) { item = try? Item(from: d) }
        }
        struct Item: Decodable {
            struct File: Decodable { let url: URL }
            struct Kinds: Decodable { let gif: File? }
            struct Sizes: Decodable { let hd: Kinds?, md: Kinds?, sm: Kinds?, xs: Kinds? }
            let slug: String, title: String?, file: Sizes
        }
        if status == 429 { throw KlipyError.limit }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { throw KlipyError.server }
        guard reply.result, let page = reply.data else {
            throw String(decoding: data, as: UTF8.self).contains("API key") ? KlipyError.badKey : KlipyError.server
        }
        var seen = Set<String>()
        return page.data.compactMap(\.item).compactMap { i in
            let f = i.file
            guard let small = f.sm?.gif ?? f.xs?.gif ?? f.md?.gif, let full = f.md?.gif ?? f.hd?.gif ?? f.sm?.gif,
                  isWeb(small.url), isWeb(full.url), seen.insert(i.slug).inserted else { return nil }
            return KlipyGif(id: i.slug, title: i.title ?? "", preview: small.url, full: full.url)
        }
    }

    /// 받은 주소는 https 만 쓴다. 폰 안의 파일 주소는 받지 않는다.
    static func isWeb(_ url: URL) -> Bool { url.scheme?.lowercased() == "https" && url.host?.isEmpty == false }

    /// 움짤 파일 받기. 보관함과 같은 크기까지만 받는다. 키보드는 메모리가 작아 큰 파일이 오면 꺼진다.
    public static func file(_ url: URL, limit: Int = LibraryStore.maxBytes, session: URLSession = Klipy.session) async throws -> Data {
        guard isWeb(url) else { throw KlipyError.server }
        let (bytes, res) = try await session.bytes(from: url)
        let size = res.expectedContentLength // 모르면 -1
        guard (res as? HTTPURLResponse)?.statusCode == 200, size <= Int64(limit) else {
            bytes.task.cancel()
            throw KlipyError.server
        }
        var got = Data(), part = [UInt8]()
        got.reserveCapacity(max(0, Int(size)))
        for try await b in bytes {
            part.append(b)
            if part.count < 65_536 { continue }
            got.append(contentsOf: part)
            part.removeAll(keepingCapacity: true)
            if got.count > limit { break }
        }
        got.append(contentsOf: part)
        guard got.count <= limit else {
            bytes.task.cancel()
            throw KlipyError.server
        }
        return got
    }
}
