import CoreGraphics

/// Double-clicking the top bar: the window fills the screen, and a second double-click puts it back.
public enum WindowFit {
    /// The window's next frame. `visible` is the screen without the menu bar and Dock, `previous`
    /// the frame it had before it was fitted, and `fallback` the size to use when there is none
    /// (Magpie was opened already filling the screen).
    public static func next(current: CGRect, visible: CGRect, previous: CGRect?, fallback: CGSize) -> CGRect {
        guard isFitted(current, in: visible) else { return visible }
        if let previous, !isFitted(previous, in: visible), visible.intersects(previous) { return previous }
        let size = CGSize(width: min(fallback.width, visible.width), height: min(fallback.height, visible.height))
        return CGRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2, width: size.width, height: size.height)
    }

    /// Whether the window already fills the screen, give or take a rounding point.
    public static func isFitted(_ frame: CGRect, in visible: CGRect) -> Bool {
        abs(frame.minX - visible.minX) <= 2 && abs(frame.minY - visible.minY) <= 2
            && abs(frame.width - visible.width) <= 2 && abs(frame.height - visible.height) <= 2
    }
}
