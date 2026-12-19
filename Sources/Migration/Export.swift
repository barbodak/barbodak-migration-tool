import CryptoKit
import Foundation

public enum ScanError: Error, Equatable {
    case wrongQR, invalid, differentBatch, conflict
}

public struct Account: Identifiable, Equatable {
    public let id: Int
    public let service: String
    public let username: String
    public let unsupported: String?
    fileprivate let raw: Data
    private let secret: Data
    private let digits: Int

    fileprivate init(_ raw: Data, id: Int) throws {
        let fields = try Message(raw, through: 7)
        guard fields.bytes.keys.allSatisfy({ (1...3).contains($0) }),
            fields.numbers.keys.allSatisfy({ (4...7).contains($0) }),
            let key = fields.bytes[1]?.first, !key.isEmpty
        else { throw ScanError.invalid }
        let label = try fields.label(2)
        let issuer = try fields.label(3)
        guard !label.isEmpty || !issuer.isEmpty else { throw ScanError.invalid }
        self.id = id
        secret = key
        let parts = label.split(separator: ":", maxSplits: 1)
        let prefix = parts.count == 2 ? String(parts[0]) : ""
        service = issuer.isEmpty ? (prefix.isEmpty ? label : prefix) : issuer
        if prefix == service, parts.count == 2 {
            username = parts[1].trimmingCharacters(in: .whitespaces)
        } else {
            username = service == label ? "" : label
        }
        let count = fields.numbers[5] ?? 1
        // Build a standard entry from understood fields only. An export version
        // or an extension cannot change the contents of the outgoing URL.
        var record = Message.block(1, key)
        if !label.isEmpty { record += Message.block(2, Data(label.utf8)) }
        if !issuer.isEmpty { record += Message.block(3, Data(issuer.utf8)) }
        record += Data([32, 1, 40, count == 2 ? 2 : 1, 48, 2])
        self.raw = record
        digits = count == 2 ? 8 : 6
        if fields.numbers[6] != 2 {
            unsupported = "Requires a time-based code"
        } else if (fields.numbers[4] ?? 1) != 1 {
            unsupported = "Unsupported algorithm"
        } else if count != 1 && count != 2 {
            unsupported = "Unsupported code length"
        } else {
            unsupported = nil
        }
    }

    /// RFC 6238 preview. Google migration records use a 30-second period.
    public func code(at date: Date) -> String? {
        guard unsupported == nil, date.timeIntervalSince1970 >= 0,
            date.timeIntervalSince1970 < Double(UInt64.max)
        else { return nil }
        let counter = UInt64(date.timeIntervalSince1970 / 30).bigEndian
        let digest = withUnsafeBytes(of: counter) {
            Array(HMAC<Insecure.SHA1>.authenticationCode(for: Data($0), using: SymmetricKey(data: secret)))
        }
        let index = Int(digest[19] & 15)
        let truncated = digest[index..<index + 4].reduce(UInt32.zero) { ($0 << 8) | UInt32($1) } & 0x7fff_ffff
        return String(format: "%0*u", Int32(digits), truncated % (digits == 8 ? 100_000_000 : 1_000_000))
    }

    // Single-account setup link. This URL contains a secret. Never log it.
    public func setupURL() -> URL? {
        guard unsupported == nil else { return nil }
        var parts = URLComponents()
        parts.scheme = "apple-otpauth"
        parts.host = "totp"
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let name = service.addingPercentEncoding(withAllowedCharacters: safe) ?? ""
        let user = username.addingPercentEncoding(withAllowedCharacters: safe) ?? ""
        parts.percentEncodedPath = "/" + name + (user.isEmpty ? "" : ":" + user)
        parts.queryItems = [
            URLQueryItem(name: "secret", value: Self.base32(secret)),
            URLQueryItem(name: "issuer", value: service),
            URLQueryItem(name: "digits", value: String(digits)),
        ]
        return parts.url
    }

    private static func base32(_ data: Data) -> String {
        let symbols = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".utf8)
        var buffer: UInt16 = 0
        var length = 0
        var output = [UInt8]()
        for byte in data {
            buffer = (buffer << 8) | UInt16(byte)
            length += 8
            while length >= 5 {
                length -= 5
                output.append(symbols[Int((buffer >> length) & 31)])
            }
        }
        if length > 0 { output.append(symbols[Int((buffer << (5 - length)) & 31)]) }
        return String(decoding: output, as: UTF8.self)
    }
}

public struct ExportPage: Equatable {
    public let accounts: [Account]
    public let index: Int
    public let total: Int
    fileprivate let batch: UInt64

    public init(_ text: String) throws {
        guard text.utf8.count <= 8192,
            let url = URLComponents(string: text),
            url.scheme == "otpauth-migration", url.host == "offline",
            let items = url.queryItems, items.count == 1, items[0].name == "data",
            let value = items[0].value
        else { throw ScanError.wrongQR }
        var base64 = value.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let missing = (4 - base64.utf8.count % 4) % 4
        guard missing != 3 else { throw ScanError.invalid }
        base64 += String(repeating: "=", count: missing)
        guard let data = Data(base64Encoded: base64) else { throw ScanError.invalid }

        // Field 2 is a version marker. A different value alone does not mean
        // the protobuf layout changed. Validate all known fields before use.
        let fields = try Message(data, recurring: 1, through: 5)
        let size = fields.numbers[3] ?? 1
        guard fields.bytes.keys.allSatisfy({ $0 == 1 }),
            fields.numbers.keys.allSatisfy({ (2...5).contains($0) }),
            let entries = fields.bytes[1], (1...128).contains(entries.count),
            (1...256).contains(size),
            (fields.numbers[4] ?? 0) < size
        else { throw ScanError.invalid }
        total = Int(size)
        let page = Int(fields.numbers[4] ?? 0)
        index = page
        batch = fields.numbers[5] ?? 0
        accounts = try entries.enumerated().map { try Account($1, id: page * 128 + $0) }
    }

    fileprivate static func handoffURL(_ selected: [Account], batch: UInt64) -> URL? {
        guard !selected.isEmpty else { return nil }
        var data = Data()
        for entry in selected { data += Message.block(1, entry.raw) }
        data += Data([16, 1, 24, 1, 32, 0, 40]) + Message.varint(batch)
        let encoded = data.base64EncodedString().addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
        return URL(string: "otpauth-migration://offline?data=" + encoded)
    }
}

public struct Batch {
    public init() {}
    public private(set) var pages: [Int: ExportPage] = [:]
    public var total: Int { pages.values.first?.total ?? 0 }
    public var complete: Bool { total > 0 && pages.count == total }
    public var missing: Int? { (0..<total).first { pages[$0] == nil } }
    public var ordered: [ExportPage] { pages.values.sorted { $0.index < $1.index } }
    public var accounts: [Account] { ordered.flatMap(\.accounts) }

    public func groups(selecting ids: Set<Int>, combined: Bool = true) -> [[Account]] {
        guard complete else { return [] }
        let pages = ordered.map { $0.accounts.filter { ids.contains($0.id) && $0.unsupported == nil } }.filter {
            !$0.isEmpty
        }
        let all = pages.flatMap { $0 }
        guard !all.isEmpty else { return [] }
        // A guided step owns the account shown in the header and sent to Passwords.
        if !combined { return all.map { [$0] } }
        // Keep combined links within scanner-sized bounds.
        if all.count <= 128, let url = ExportPage.handoffURL(all, batch: ordered[0].batch),
            url.absoluteString.utf8.count <= 8192
        {
            return [all]
        }
        return pages
    }

    public func handoffURL(for group: [Account]) -> URL? {
        guard complete, let first = pages[0], !group.isEmpty, group.allSatisfy({ $0.unsupported == nil }) else {
            return nil
        }
        return ExportPage.handoffURL(group, batch: first.batch)
    }

    @discardableResult
    public mutating func add(_ page: ExportPage) throws -> Bool {
        if let first = pages.values.first, first.batch != page.batch || first.total != page.total {
            throw ScanError.differentBatch
        }
        if let existing = pages[page.index] {
            guard existing == page else { throw ScanError.conflict }
            return false
        }
        pages[page.index] = page
        return true
    }
}
