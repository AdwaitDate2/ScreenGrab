import CoreGraphics

/// Puts recognized lines into reading order: columns and panels stay separate,
/// indentation is kept, and paragraph gaps become blank lines.
enum TextLayout {
    static func assemble(_ lines: [TextLine]) -> String {
        guard !lines.isEmpty else { return "" }
        let heights = lines.map(\.box.height).sorted()
        return blocks(lines, unit: heights[heights.count / 2])
            .map { render($0, unit: heights[heights.count / 2]) }.joined(separator: "\n\n")
    }

    /// Recursive XY-cut: split at the widest empty band until none is left.
    private static func blocks(_ lines: [TextLine], unit: CGFloat) -> [[TextLine]] {
        guard lines.count > 1 else { return [lines] }
        let column = widestGap(lines.map { ($0.box.minX, $0.box.maxX) })
        let row = widestGap(lines.map { ($0.box.minY, $0.box.maxY) })
        let columnScore = column.size / (unit * 1.8)
        let rowScore = row.size / (unit * 1.6)
        guard max(columnScore, rowScore) > 1 else { return [lines] }

        let vertical = columnScore >= rowScore
        let cut = vertical ? column.at : row.at
        let first = lines.filter { (vertical ? $0.box.midX : $0.box.midY) < cut }
        let second = lines.filter { (vertical ? $0.box.midX : $0.box.midY) >= cut }
        if vertical, isTable(first, second) {
            guard rowScore > 1 else { return [lines] }
            let above = lines.filter { $0.box.midY < row.at }
            let below = lines.filter { $0.box.midY >= row.at }
            return blocks(above, unit: unit) + blocks(below, unit: unit)
        }
        return blocks(first, unit: unit) + blocks(second, unit: unit)
    }

    /// Short cells that line up row by row are a table, not separate columns of text.
    private static func isTable(_ left: [TextLine], _ right: [TextLine]) -> Bool {
        let (few, many) = left.count < right.count ? (left, right) : (right, left)
        let lengths = (left + right).map(\.text.count).sorted()
        guard few.count >= 2, lengths[lengths.count / 2] <= 20 else { return false }
        let aligned = few.filter { a in
            many.contains { abs($0.box.midY - a.box.midY) < 0.35 * min($0.box.height, a.box.height) }
        }
        return Double(aligned.count) >= 0.8 * Double(few.count)
    }

    private static func widestGap(_ spans: [(CGFloat, CGFloat)]) -> (size: CGFloat, at: CGFloat) {
        let sorted = spans.sorted { $0.0 < $1.0 }
        var end = sorted[0].1
        var best: (size: CGFloat, at: CGFloat) = (0, 0)
        for span in sorted.dropFirst() {
            if span.0 - end > best.size { best = (span.0 - end, (span.0 + end) / 2) }
            end = max(end, span.1)
        }
        return best
    }

    private static func render(_ lines: [TextLine], unit: CGFloat) -> String {
        var rows: [[TextLine]] = []
        for line in lines.sorted(by: { $0.box.midY < $1.box.midY }) {
            if let last = rows.last,
               abs(last[0].box.midY - line.box.midY) < 0.5 * min(last[0].box.height, line.box.height) {
                rows[rows.count - 1].append(line)
            } else {
                rows.append([line])
            }
        }
        let left = lines.map(\.box.minX).min()!
        let characters = lines.reduce(0) { $0 + $1.text.count }
        let charWidth = max(1, lines.reduce(0) { $0 + $1.box.width } / CGFloat(max(1, characters)))

        return rows.map { row in
            let sorted = row.sorted { $0.box.minX < $1.box.minX }
            let indent = Int(((sorted[0].box.minX - left) / charWidth).rounded())
            let prefix = indent >= 2 && indent <= 24 ? String(repeating: " ", count: indent) : ""
            // Tabs between cells, so tables paste into spreadsheets.
            var text = prefix + sorted[0].text
            for (previous, next) in zip(sorted, sorted.dropFirst()) {
                text += (next.box.minX - previous.box.maxX > unit ? "\t" : " ") + next.text
            }
            return text
        }.joined(separator: "\n")
    }
}
