import Foundation

/// PDF selections arrive as plain text. Detect displays before paragraph splitting so
/// bounds, continuation lines and equation numbers can be associated with their equation.
enum PDFMath {
    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern)
    }
    private static func range(_ s: String) -> NSRange { NSRange(s.startIndex..., in:s) }
    private static func has(_ pattern: NSRegularExpression, _ s: String) -> Bool {
        pattern.firstMatch(in:s, range:range(s)) != nil
    }
    private static let tagged = [
        regex(#"(?s)\\begin\{(equation\*?|align\*?|alignat\*?|gather\*?|multline\*?|displaymath)\}.*?\\end\{\1\}"#),
        regex(#"(?s)\\\[.*?\\\]|\\\(.*?\\\)"#),
        regex(#"(?s)(?<!\\)\$\$.*?(?<!\\)\$\$"#),
        // A closing delimiter followed by a digit may instead start the next dollar amount.
        regex(#"(?<![\\$])\$(?![\s$])[^$\n]+?(?<![\\\s])\$(?![\d$])"#)
    ]
    private static let label = regex(#"^\s*\((?:[A-Za-z]\.?\s*)?\d+(?:\.\d+)*(?:[a-z])?\)[.,;]?\s*$"#)
    private static let operatorMark = regex(#"[=≈≡≠≤≥∝∑Σ∏∫√∂∇∞×÷±^_+]|[<>]|[−/∗]"#)
    private static let words = regex(#"[\p{L}\p{M}]+"#)
    private static let mathWords: Set<String> = ["mc","mc2","npv","gdp","roi","log","ln","exp","cos","sin","tan","max","min","arg","argmax","argmin","lim","sum","var","cov","pr","prob","det","sup","inf"]
    private static let proseWords: Set<String> = ["of","as","to","we","the","or","by","on","and","at","is","in","an"]
    private static let indexWord = regex(#"^[A-Za-z][ijknstfgpr]{0,3}$"#)
    private static let greek = regex(#"[\p{Greek}]"#)
    private static let reported = regex(#"(?i)(?<![\p{L}\d])(?:p(?:[- ]?value)?|n|r(?:²|\^?2)|se|sd)\s*[=<>≤≥≈]\s*[−-]?(?:\d+(?:[.,]\d+)*|\.\d+)(?:\s*%)?(?![\p{L}\d])"#)
    private static let simpleAssignment = regex(#"^[\p{L}][\p{L}\p{M}\d_{}]*\s*[=≈]\s*\p{L}[\p{L}\d_]*(?:[.,;]|\s*\([A-Za-z.\d]+\))?$"#)
    private static let formula: NSRegularExpression = {
        let suffix = #"[\p{M}\d₀-₉ₐ-ₜᵢⱼᵗ⁰¹²³⁴⁵⁶⁷⁸⁹]*(?:_(?:\{[A-Za-z\d,]+\}|[A-Za-z\d]+))?"#
        let symbol = #"(?:mc|[\p{Greek}]+(?:[A-Za-z][ijkntsf]{0,3})?|[A-Za-z][ijktnsf]{0,2})"# + suffix
        let number = #"(?:\d+(?:\.\d+)?|\.\d+)"#
        let atom = "(?:" + number + "|" + symbol + ")"
        let argument = #"\([\p{Greek}a-zA-Z\d, +*/−^_-]{1,24}\)"#
        let factor = atom + "(?:" + argument + ")?"
        // Greek coefficients are often separated from their covariate by a PDF word space.
        let term = "(?:" + #"[\p{Greek}]\h+[A-Z][ijktnsf]{0,3}"# + suffix + "|" + factor + ")"
        let op = #"[+−*/×÷^∗-]"#
        return regex(#"(?<![\p{L}\p{N}_])"# + term + #"\h*[=≈≡≠≤≥<>]\h*[−-]?"# + term + "(?:\\h*" + op + "\\h*" + term + #")*(?![\p{L}\p{N}_])(?:\h*\(\d+(?:\.\d+)*\))?"#)
    }()

    private static func looksSymbolic(_ text: String) -> Bool {
        let s = text.precomposedStringWithCompatibilityMapping
        return words.matches(in:s,range:range(s)).allSatisfy { match in
            let w = (s as NSString).substring(with:match.range)
            if proseWords.contains(w.lowercased()) { return false }
            if mathWords.contains(w.lowercased()) || has(indexWord,w) { return true }
            return has(greek,w) && w.count <= 6
        }
    }

    private enum Line { case display, fragment, blank, prose }
    private static func classify(_ raw: String) -> Line {
        let s = raw.trimmingCharacters(in:.whitespaces)
        if s.isEmpty { return .blank }
        if has(reported,s) { return .prose }
        if has(label,s) { return .fragment }
        let mathematical = has(words,s) || s.range(of:#"[=≈≠≤≥∑∏∫√∂∇∞]"#,options:.regularExpression) != nil
        if mathematical && has(operatorMark,s) && (looksSymbolic(s) || has(simpleAssignment,s)) { return .display }
        if s.count < 75, looksSymbolic(s),
           (has(words,s) || s.range(of:#"^(?:\d{1,2}|[()\[\],⋯…∣|]+)$"#,options:.regularExpression) != nil) {
            return .fragment
        }
        return .prose
    }

    private static func clearInline(_ line: String) -> String {
        let full = range(line), original = line as NSString
        let keep = reported.matches(in:line,range:full).map(\.range)
        let output = NSMutableString(string:line)
        var changed = false
        for match in formula.matches(in:line,range:full).reversed() {
            if keep.contains(where:{ NSIntersectionRange($0,match.range).length > 0 }) { continue }
            // Preserve numeric comparisons in running prose, e.g. "5 < 10".
            let expression = original.substring(with:match.range)
            guard has(words,expression) else { continue }
            output.replaceCharacters(in:match.range,with:"")
            changed = true
        }
        guard changed else { return line }
        return (output as String).replacingOccurrences(of:#"\(\h*\)"#,with:"",options:.regularExpression)
            .replacingOccurrences(of:#"\.\h+\(\d+(?:\.\d+)*\)(?=\h|$)"#,with:".",options:.regularExpression)
            .replacingOccurrences(of:#"\h{2,}"#,with:" ",options:.regularExpression)
            .replacingOccurrences(of:#"\h+([,.;:!?])"#,with:"$1",options:.regularExpression)
    }

    /// Accept only ordered source excerpts. A model response that spells out a formula
    /// in new words cannot become speech in the default academic preset.
    static func joinExcerpts(_ excerpts: [String], from source: String) throws -> String {
        func normalized(_ s: String) -> String { s.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ") }
        let original = normalized(source)
        var cursor = original.startIndex
        var kept = [String]()
        for piece in excerpts {
            let words = normalized(piece)
            if words.isEmpty { continue }
            guard let found = original.range(of:words,options:.literal,range:cursor..<original.endIndex) else {
                throw Issue("Gemini rewrote part of the selection. Use Preview to retry or use a local cleanup preset.")
            }
            kept.append(String(original[found])); cursor = found.upperBound
        }
        return kept.joined(separator:" ").replacingOccurrences(of:#" +([,.;:!?])"#,with:"$1",options:.regularExpression)
    }

    static func removingTaggedMath(from text: String) -> String {
        var source = text
        for exp in tagged { source = exp.stringByReplacingMatches(in:source,range:range(source),withTemplate:" ") }
        return source
    }
    static func removingEquations(from text: String) -> String {
        var source = removingTaggedMath(from:text)
        source = source.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n")
        source = source.replacingOccurrences(of:"\u{2028}",with:"\n").replacingOccurrences(of:"\u{2029}",with:"\n\n")
        let lines = source.components(separatedBy:"\n")
        let kinds = lines.map(classify)
        var out = [String](), i = 0
        while i < lines.count {
            if kinds[i] == .prose || kinds[i] == .blank { out.append(clearInline(lines[i])); i += 1; continue }
            let start = i
            var hasDisplay = false
            while i < lines.count && (kinds[i] == .display || kinds[i] == .fragment) {
                if kinds[i] == .display { hasDisplay = true }
                i += 1
            }
            if hasDisplay {
                // Some viewers give the display number a separate paragraph.
                var next = i
                while next < lines.count && kinds[next] == .blank { next += 1 }
                if next < lines.count && has(label,lines[next]) { i = next + 1 }
                out.append("")
            } else { out.append(contentsOf:lines[start..<i]) }
        }
        return out.joined(separator:"\n").trimmingCharacters(in:.whitespacesAndNewlines)
    }
}
