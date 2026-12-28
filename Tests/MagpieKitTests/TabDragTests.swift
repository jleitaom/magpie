import MagpieKit
import Testing

struct TabDragTests {
    // Starts: 0, 102, 144, 226. Ends at 286.
    private let widths: [Double] = [100, 40, 80, 60]
    private func drag(_ moving: Int) throws -> TabDrag { try #require(TabDrag(widths: widths, gap: 2, moving: moving)) }

    @Test("a tab stays between the two ends of the row")
    func clamped() throws {
        let drag = try drag(1)
        #expect(drag.travel(for: 30) == 30)
        #expect(drag.travel(for: -900) == -102)
        #expect(drag.travel(for: 900) == 144)
    }

    @Test("it passes a neighbour at that tab's middle, not before")
    func passing() throws {
        let drag = try drag(0)
        #expect(drag.target(for: 0) == 0)
        #expect(drag.target(for: 21) == 0)
        #expect(drag.target(for: 23) == 1)
        #expect(try self.drag(3).target(for: -41) == 3)
        #expect(try self.drag(3).target(for: -43) == 2)
    }

    @Test("every tab, wide or narrow, can reach both ends", arguments: 0..<4)
    func ends(moving: Int) throws {
        let drag = try drag(moving)
        #expect(drag.target(for: -900) == 0)
        #expect(drag.target(for: 900) == 3)
    }

    @Test("settled, the tabs fill the row in the new order with no gap or overlap", arguments: 0..<4, 0..<4)
    func settled(moving: Int, target: Int) throws {
        let drag = try drag(moving)
        var starts: [Double] = [], x = 0.0
        for width in widths { starts.append(x); x += width + 2 }
        let placed = widths.indices.map { index in
            (start: starts[index] + (index == moving ? drag.restingOffset(at: target) : drag.shift(of: index, target: target)), width: widths[index])
        }.sorted { $0.start < $1.start }
        var edge = 0.0
        for tab in placed { #expect(tab.start == edge); edge += tab.width + 2 }
        #expect(drag.target(for: drag.restingOffset(at: target)) == target)
    }

    @Test("one tab alone has nowhere to go")
    func alone() {
        #expect(TabDrag(widths: [80], gap: 2, moving: 0) == nil)
        #expect(TabDrag(widths: widths, gap: 2, moving: 4) == nil)
    }
}
