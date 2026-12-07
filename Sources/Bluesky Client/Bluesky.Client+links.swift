public import Bluesky_App

extension Bluesky.Client {
    /// A link facet for every `http://` or `https://` address in `text`, over that address's bytes. An
    /// address runs to the next white space; a full stop, comma, colon, semicolon, question mark, exclamation
    /// mark or quotation mark at its end is not part of it, nor a closing bracket that has no opening one
    /// inside it to match.
    public static func links(in text: String) -> [Bluesky.App.Richtext.Facet] {
        var facets: [Bluesky.App.Richtext.Facet] = []
        var bytes: [UInt8] = []
        bytes.reserveCapacity(text.utf8.count)
        bytes.append(contentsOf: text.utf8)
        var index = 0
        while index < bytes.count {
            guard let scheme = scheme(in: bytes, at: index), index == 0 || !word(bytes[index - 1]) else {
                index += 1
                continue
            }
            var end = index + scheme
            while end < bytes.count, !space(bytes[end]) { end += 1 }
            end = trimmed(bytes, from: index, to: end)
            if end > index + scheme {
                let uri = String(decoding: bytes[index..<end], as: UTF8.self)
                facets.append(.init(start: index, end: end, features: [.link(uri)]))
            }
            index = max(end, index + scheme)
        }
        return facets
    }

    /// The length of `http://` or `https://` when `bytes` has it at `index`.
    private static func scheme(in bytes: [UInt8], at index: Int) -> Int? {
        for scheme in ["https://", "http://"] where bytes[index...].starts(with: scheme.utf8) {
            return scheme.utf8.count
        }
        return nil
    }

    private static func space(_ byte: UInt8) -> Bool {
        byte == 0x20 || (0x09...0x0D).contains(byte)
    }

    private static func word(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte) || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
            || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }

    /// The end of the address from `start` once the marks that close a sentence are taken off it.
    private static func trimmed(_ bytes: [UInt8], from start: Int, to end: Int) -> Int {
        var end = end
        while end > start {
            let last = bytes[end - 1]
            if [UInt8(ascii: "."), UInt8(ascii: ","), UInt8(ascii: ":"), UInt8(ascii: ";"), UInt8(ascii: "?"), UInt8(ascii: "!"), UInt8(ascii: "\""), UInt8(ascii: "'")]
                .contains(last)
            {
                end -= 1
            } else if last == UInt8(ascii: ")"), bytes[start..<end].count(where: { $0 == last }) > bytes[start..<end].count(where: { $0 == UInt8(ascii: "(") }) {
                end -= 1
            } else {
                break
            }
        }
        return end
    }
}
