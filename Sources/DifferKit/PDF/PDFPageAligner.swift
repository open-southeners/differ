import Foundation

/// Two pages shown against each other; nil on the side where a page was inserted or removed.
public struct PDFPagePair: Sendable, Hashable, Identifiable {
    public var old: Int?
    public var new: Int?

    public init(old: Int?, new: Int?) {
        self.old = old
        self.new = new
    }

    public var id: String { "\(old.map(String.init) ?? "-")/\(new.map(String.init) ?? "-")" }
}

/// Decides which old page each new page is compared with.
public enum PDFPageAligner {
    /// Same page count: page N against page N, since pages were most likely edited in place. Otherwise pages are
    /// matched by their text, so an inserted or removed page doesn't make every later page differ; removed and
    /// inserted pages that stand in the same spot are paired up as edited pages.
    public static func align(old: [String], new: [String]) -> [PDFPagePair] {
        if old.count == new.count {
            return old.indices.map { PDFPagePair(old: $0, new: $0) }
        }
        let a = old.map(normalize)
        let b = new.map(normalize)
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in b.difference(from: a) {
            switch change {
            case let .remove(offset, _, _): removed.insert(offset)
            case let .insert(offset, _, _): inserted.insert(offset)
            }
        }
        var pairs: [PDFPagePair] = []
        var i = 0
        var j = 0
        while i < a.count || j < b.count {
            var gone: [Int] = []
            var added: [Int] = []
            while i < a.count, removed.contains(i) { gone.append(i); i += 1 }
            while j < b.count, inserted.contains(j) { added.append(j); j += 1 }
            pairs += pairUp(gone: gone, added: added, old: a, new: b)
            if i < a.count, j < b.count, !removed.contains(i), !inserted.contains(j) {
                pairs.append(PDFPagePair(old: i, new: j))
                i += 1
                j += 1
            } else if gone.isEmpty, added.isEmpty {
                // Only one side has pages left.
                if i < a.count { pairs.append(PDFPagePair(old: i, new: nil)); i += 1 }
                if j < b.count { pairs.append(PDFPagePair(old: nil, new: j)); j += 1 }
            }
        }
        return pairs
    }

    /// Pairs the removed and inserted pages of one changed stretch, in order, each with the page whose words it
    /// shares most; pages left over stand alone.
    static func pairUp(gone: [Int], added: [Int], old: [String], new: [String]) -> [PDFPagePair] {
        let m = gone.count
        let n = added.count
        guard m > 0, n > 0 else {
            return gone.map { PDFPagePair(old: $0, new: nil) } + added.map { PDFPagePair(old: nil, new: $0) }
        }
        let oldWords = gone.map { Set(old[$0].split(separator: " ")) }
        let newWords = added.map { Set(new[$0].split(separator: " ")) }
        func similarity(_ i: Int, _ j: Int) -> Double {
            let union = oldWords[i].union(newWords[j]).count
            // Pages without text (scans) still pair up, just weakly.
            return union == 0 ? 0.01 : Double(oldWords[i].intersection(newWords[j]).count) / Double(union) + 0.01
        }
        // best[i][j]: the highest total similarity pairing the first i removed with the first j inserted pages.
        var best = Array(repeating: Array(repeating: 0.0, count: n + 1), count: m + 1)
        for i in 1 ... m {
            for j in 1 ... n {
                best[i][j] = max(best[i - 1][j - 1] + similarity(i - 1, j - 1), best[i - 1][j], best[i][j - 1])
            }
        }
        var reversed: [PDFPagePair] = []
        var i = m
        var j = n
        while i > 0 || j > 0 {
            if i > 0, j > 0, best[i][j] == best[i - 1][j - 1] + similarity(i - 1, j - 1) {
                reversed.append(PDFPagePair(old: gone[i - 1], new: added[j - 1])); i -= 1; j -= 1
            } else if i > 0, j == 0 || best[i][j] == best[i - 1][j] {
                reversed.append(PDFPagePair(old: gone[i - 1], new: nil)); i -= 1
            } else {
                reversed.append(PDFPagePair(old: nil, new: added[j - 1])); j -= 1
            }
        }
        return reversed.reversed()
    }

    /// Ignores differences in spacing and line breaks, which text extraction doesn't keep stable.
    public static func normalize(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
