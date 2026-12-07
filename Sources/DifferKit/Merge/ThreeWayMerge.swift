import Foundation

/// Merges two edited versions of a text against their common ancestor, line by line (diff3).
public enum ThreeWayMerge {
    public static func merge(base: String, ours: String, theirs: String) -> [MergeChunk] {
        merge(base: lines(base), ours: lines(ours), theirs: lines(theirs))
    }

    public static func merge(base: [String], ours: [String], theirs: [String]) -> [MergeChunk] {
        let inOurs = matches(base, ours)
        let inTheirs = matches(base, theirs)
        var chunks: [MergeChunk] = []
        func add(_ kind: MergeChunk.Kind, _ b: ArraySlice<String>, _ o: ArraySlice<String>, _ t: ArraySlice<String>) {
            guard !(b.isEmpty && o.isEmpty && t.isEmpty) else { return }
            // Neighbouring unchanged stretches read as one.
            if kind == .unchanged, let last = chunks.last, last.kind == .unchanged {
                chunks[chunks.count - 1].base += b
                chunks[chunks.count - 1].ours += o
                chunks[chunks.count - 1].theirs += t
                return
            }
            chunks.append(MergeChunk(id: chunks.count, kind: kind, base: Array(b), ours: Array(o), theirs: Array(t)))
        }

        var i = 0, a = 0, b = 0
        while i < base.count || a < ours.count || b < theirs.count {
            // Lines all three sides keep in place.
            let start = i
            while i < base.count, inOurs[i] == a + (i - start), inTheirs[i] == b + (i - start) { i += 1 }
            if i > start {
                add(.unchanged, base[start ..< i], ours[a ..< a + (i - start)], theirs[b ..< b + (i - start)])
                a += i - start
                b += i - start
                continue
            }
            // The next base line both sides still have ends this changed stretch.
            var k = i
            while k < base.count, inOurs[k] == nil || inTheirs[k] == nil { k += 1 }
            let endA = k < base.count ? inOurs[k]! : ours.count
            let endB = k < base.count ? inTheirs[k]! : theirs.count
            let baseSlice = base[i ..< k]
            let oursSlice = ours[a ..< endA]
            let theirsSlice = theirs[b ..< endB]
            let oursChanged = !oursSlice.elementsEqual(baseSlice)
            let theirsChanged = !theirsSlice.elementsEqual(baseSlice)
            let kind: MergeChunk.Kind =
                !oursChanged && !theirsChanged ? .unchanged
                : !theirsChanged ? .ours
                : !oursChanged ? .theirs
                : oursSlice.elementsEqual(theirsSlice) ? .both
                : .conflict
            add(kind, baseSlice, oursSlice, theirsSlice)
            i = k
            a = endA
            b = endB
        }
        return chunks
    }

    /// For each base line, where it sits in `other` if it was kept, else nil.
    static func matches(_ base: [String], _ other: [String]) -> [Int?] {
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in other.difference(from: base) {
            switch change {
            case let .remove(offset, _, _): removed.insert(offset)
            case let .insert(offset, _, _): inserted.insert(offset)
            }
        }
        var result = [Int?](repeating: nil, count: base.count)
        var j = 0
        for i in base.indices where !removed.contains(i) {
            while inserted.contains(j) { j += 1 }
            result[i] = j
            j += 1
        }
        return result
    }

    /// Splits text into lines that keep their `\n` (or `\r\n`); only the last may lack one.
    public static func lines(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for scalar in text.unicodeScalars {
            current.unicodeScalars.append(scalar)
            if scalar == "\n" {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    /// Git-style conflict markers for a chunk, as a fallback "edit" starting point.
    public static func conflictMarkers(_ chunk: MergeChunk, oursName: String, theirsName: String) -> String {
        func block(_ lines: [String]) -> String {
            let text = lines.joined()
            return text.isEmpty || text.hasSuffix("\n") ? text : text + "\n"
        }
        return "<<<<<<< \(oursName)\n" + block(chunk.ours) + "=======\n" + block(chunk.theirs) + ">>>>>>> \(theirsName)\n"
    }
}
