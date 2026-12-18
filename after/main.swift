    func header(_ script: String) -> [String: String] {
        var fields: [String: String] = [:]
        let text = script.drop { $0 == "\u{FEFF}" || $0.isWhitespace }
        // The comment closes after its `/*`: `/*/` doesn't close it, and cutting up to that `*/` would run backwards.
        guard text.hasPrefix("/*"), case let body = text.dropFirst(2), let end = body.range(of: "*/") else { return fields }
        for line in body[..<end.lowerBound].split(whereSeparator: \.isNewline) {
            let content = line.drop { $0 == " " || $0 == "\t" || $0 == "*" || $0 == "!" }
            guard content.hasPrefix("@") else { continue }
            let parts = content.dropFirst().split(maxSplits: 1, whereSeparator: \.isWhitespace)
            guard parts.count == 2 else { continue }
            let key = String(parts[0]), value = String(parts[1].trimmingCharacters(in: .whitespaces).prefix(200))
            if fields[key] == nil, !value.isEmpty { fields[key] = value }
        }
        return fields
    }

import Foundation
let cases: [String] = [
  "/*!\n * @name Fake FM\n * @version v1.2.0\n */\nconst x = 1",
  "/**/ x",
  "const x = 1",
  "/*/\n * @name Slash\n */",
  "/*/",
]
let i = Int(CommandLine.arguments[1])!
let h = header(cases[i])
print("case \(i): \(h.sorted { $0.key < $1.key })")
