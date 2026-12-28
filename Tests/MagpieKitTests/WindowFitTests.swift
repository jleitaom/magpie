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
}
