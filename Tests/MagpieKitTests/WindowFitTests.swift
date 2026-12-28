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
