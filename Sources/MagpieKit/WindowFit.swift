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

    /// What a window that can't be smaller than `minimum` fills on this screen: all of it, or a
    /// little more when the screen is smaller than that, from its top left corner.
    public static func area(visible: CGRect, minimum: CGSize) -> CGRect {
        let width = max(visible.width, minimum.width), height = max(visible.height, minimum.height)
        return CGRect(x: visible.minX, y: visible.maxY - height, width: width, height: height)
    }

    /// The most Stage Manager keeps for its strip of windows, at one side of the screen.
    static let strip: CGFloat = 240

    /// Whether the window already fills the screen, give or take a rounding point. With Stage
    /// Manager on, macOS narrows a window that fills the screen to leave its strip free, and
    /// that still counts.
    public static func isFitted(_ frame: CGRect, in visible: CGRect) -> Bool {
        let left = frame.minX - visible.minX, right = visible.maxX - frame.maxX
        return abs(frame.minY - visible.minY) <= 2 && abs(frame.height - visible.height) <= 2
            && min(left, right) >= -2 && min(left, right) <= 2 && max(left, right) <= strip
    }
}
