import Foundation

// Bound every read before slicing. A malformed QR must never trap or start an import.
struct Message {
    private(set) var numbers: [Int: UInt64] = [:]
    private(set) var bytes: [Int: [Data]] = [:]

    init(_ data: Data, recurring: Int? = nil, through lastKnownField: Int = .max) throws {
        var offset = data.startIndex
        func varint() throws -> UInt64 {
            var value: UInt64 = 0
            for shift in stride(from: 0, through: 63, by: 7) {
                guard offset < data.endIndex else { throw ScanError.invalid }
                let b = data[offset]
                offset += 1
                guard shift < 63 || b <= 1 else { throw ScanError.invalid }
                value |= UInt64(b & 127) << shift
                if b < 128 { return value }
            }
            throw ScanError.invalid
        }
        while offset < data.endIndex {
            let tag = try varint()
            guard tag >= 8, tag <= UInt32.max else { throw ScanError.invalid }
            let key = Int(tag >> 3)
            // Later schema revisions can append fields. Skip their values without
            // retaining or forwarding them. Even skipped fields must be well formed.
            if key > lastKnownField {
                let length: UInt64
                switch tag & 7 {
                case 0:
                    _ = try varint()
                    continue
                case 1: length = 8
                case 2: length = try varint()
                case 5: length = 4
                default: throw ScanError.invalid
                }
                guard length <= data.endIndex - offset else { throw ScanError.invalid }
                offset += Int(length)
                continue
            }
            guard numbers[key] == nil, bytes[key] == nil || recurring == key else {
                throw ScanError.invalid
            }
            switch tag & 7 {
            case 0: numbers[key] = try varint()
            case 2:
                let size = try varint()
                guard size <= data.endIndex - offset else { throw ScanError.invalid }
                bytes[key, default: []].append(data[offset..<(offset + Int(size))])
                offset += Int(size)
            default: throw ScanError.invalid
            }
        }
    }

    func label(_ field: Int) throws -> String {
        guard let data = bytes[field]?.first else { return "" }
        guard let value = String(data: data, encoding: .utf8),
            value.rangeOfCharacter(from: .controlCharacters) == nil,
            !value.unicodeScalars.contains(where: { $0.properties.isBidiControl })
        else { throw ScanError.invalid }
        return value.trimmingCharacters(in: .whitespaces)
    }

    static func varint(_ n: UInt64) -> Data {
        var rest = n
        var result = Data()
        while rest >= 128 {
            result.append(UInt8(rest & 127) | 128)
            rest >>= 7
        }
        result.append(UInt8(rest))
        return result
    }

    static func block(_ field: UInt8, _ data: Data) -> Data {
        Data([field << 3 | 2]) + varint(UInt64(data.count)) + data
    }
}
