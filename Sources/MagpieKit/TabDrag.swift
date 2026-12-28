/// Dragging one tab along a row of tabs, the way browser tabs move: the tab follows the pointer
/// between the two ends of the row, and the ones it passes step into the space it left.
/// Everything is measured from where the tabs stood when the drag began, so nothing can jitter.
public struct TabDrag: Equatable, Sendable {
    public let moving: Int
    private let widths: [Double]
    private let gap: Double

    /// Nil when there's nothing to slide past.
    public init?(widths: [Double], gap: Double, moving: Int) {
        guard widths.count > 1, widths.indices.contains(moving) else { return nil }
        self.widths = widths
        self.gap = gap
        self.moving = moving
    }

    /// How far the tab moves for a pointer that moved `translation`: never past either end.
    public func travel(for translation: Double) -> Double {
        min(max(translation, restingOffset(at: 0)), restingOffset(at: widths.count - 1))
    }

    /// The place it would take: it passes a neighbour when its leading edge crosses that tab's
    /// middle. (Its own middle wouldn't do: a wide tab could never pass a narrow one at the end.)
    public func target(for translation: Double) -> Int {
        let left = start(of: moving) + travel(for: translation), right = left + widths[moving]
        let passedRight = widths.indices.filter { $0 > moving && right > middle(of: $0) }.count
        let passedLeft = widths.indices.filter { $0 < moving && left < middle(of: $0) }.count
        return moving + passedRight - passedLeft
    }

    /// How far tab `index` steps aside while the dragged one is headed for `target`.
    public func shift(of index: Int, target: Int) -> Double {
        if index > moving, index <= target { return -(widths[moving] + gap) }
        if index < moving, index >= target { return widths[moving] + gap }
        return 0
    }

    /// The dragged tab's offset once it has settled at `target`.
    public func restingOffset(at target: Int) -> Double {
        if target >= moving {
            return widths[(moving + 1)..<(target + 1)].reduce(0) { $0 + $1 + gap }
        }
        return -widths[target..<moving].reduce(0) { $0 + $1 + gap }
    }

    private func start(of index: Int) -> Double { widths[..<index].reduce(0) { $0 + $1 + gap } }
    private func middle(of index: Int) -> Double { start(of: index) + widths[index] / 2 }
}
