import CoreGraphics
import Testing
@testable import MagpieKit

struct WindowFitTests {
    let screen = CGRect(x: 0, y: 80, width: 1512, height: 870)
    let window = CGRect(x: 100, y: 120, width: 1200, height: 800)
    let fallback = CGSize(width: 1200, height: 800)

    @Test func fillsTheScreenThenGoesBack() {
        let fitted = WindowFit.next(current: window, visible: screen, previous: nil, fallback: fallback)
        #expect(fitted == screen)
        #expect(WindowFit.next(current: fitted, visible: screen, previous: window, fallback: fallback) == window)
    }

    @Test func withNothingToGoBackToItCentersTheDefaultSize() {
        let next = WindowFit.next(current: screen, visible: screen, previous: nil, fallback: fallback)
        #expect(next.size == fallback)
        #expect(next.midX == screen.midX && next.midY == screen.midY)
    }

    @Test func aSmallScreenLimitsTheDefaultSize() {
        let small = CGRect(x: 0, y: 0, width: 1100, height: 600)
        #expect(WindowFit.next(current: small, visible: small, previous: nil, fallback: fallback) == small)
    }

    @Test("on a screen smaller than the window can be, it still fits and goes back")
    func aScreenSmallerThanTheWindow() {
        let small = CGRect(x: 0, y: 60, width: 1024, height: 677)
        let area = WindowFit.area(visible: small, minimum: CGSize(width: 1040, height: 592))
        #expect(area == CGRect(x: 0, y: 60, width: 1040, height: 677))
        let before = CGRect(x: -88, y: 60, width: 1200, height: 677)
        let fitted = WindowFit.next(current: before, visible: area, previous: nil, fallback: fallback)
        #expect(fitted == area)
        #expect(WindowFit.next(current: fitted, visible: area, previous: before, fallback: fallback) == before)
        // Too short as well: the top of the window stays on the screen.
        #expect(WindowFit.area(visible: CGRect(x: 0, y: 60, width: 1024, height: 500), minimum: CGSize(width: 1040, height: 592)).maxY == 560)
        // Any larger screen is filled exactly.
        #expect(WindowFit.area(visible: screen, minimum: CGSize(width: 1040, height: 592)) == screen)
    }

    @Test func aFrameFromAScreenThatIsGoneIsNotUsed() {
        let elsewhere = CGRect(x: 4000, y: 0, width: 1200, height: 800)
        let next = WindowFit.next(current: screen, visible: screen, previous: elsewhere, fallback: fallback)
        #expect(screen.contains(next))
    }

    @Test("a window Stage Manager narrowed for its strip still counts as filling the screen")
    func stageManager() {
        let screen = CGRect(x: -539, y: 982, width: 2560, height: 1410)
        let narrowed = CGRect(x: -339, y: 982, width: 2360, height: 1410)
        let before = CGRect(x: 100, y: 1100, width: 1200, height: 800)
        #expect(WindowFit.isFitted(narrowed, in: screen))
        #expect(WindowFit.next(current: narrowed, visible: screen, previous: before, fallback: CGSize(width: 1200, height: 800)) == before)
        // Half the screen is a tiled window, not a fitted one.
        #expect(!WindowFit.isFitted(CGRect(x: -539, y: 982, width: 1280, height: 1410), in: screen))
    }
}
