import AppKit
import MagpieKit
import SwiftUI

/// Hides the title bar and centers the traffic lights in the 56 pt top bar band
/// (notes/design/KIT.md "Window"). SwiftUI has no API for the buttons' position, so this
/// reaches the NSWindow. AppKit moves them back on resize, so it re-applies then.
struct WindowChrome: NSViewRepresentable {
    var firstButtonCenter = Metric.trafficLights
    var buttonSpacing = Metric.trafficLightSpacing

    func makeNSView(context: Context) -> NSView {
        let view = ChromeView()
        view.configure = { [firstButtonCenter, buttonSpacing] window in
            Self.configure(window, center: firstButtonCenter, spacing: buttonSpacing)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private static func configure(_ window: NSWindow, center: CGPoint, spacing: CGFloat) {
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        for (index, type) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].enumerated() {
            guard let button = window.standardWindowButton(type), let container = button.superview else { continue }
            let x = center.x + CGFloat(index) * spacing
            button.setFrameOrigin(NSPoint(x: x - button.frame.width / 2,
                                          y: container.frame.height - center.y - button.frame.height / 2))
        }
    }

    private final class ChromeView: NSView {
        var configure: ((NSWindow) -> Void)?
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            DispatchQueue.main.async { [weak self] in self?.configure?(window) }
            for name in [NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification,
                         NSWindow.didExitFullScreenNotification, NSWindow.didBecomeKeyNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.configure?(window) }
                })
            }
        }
    }
}

/// Fits the window to the screen and back (`WindowFit` in MagpieKit): a double-click on the top
/// bar, or Window → Fit to Screen.
enum WindowFitter {
    /// Where each window was before it was fitted.
    private static let previous = NSMapTable<NSWindow, NSValue>.weakToStrongObjects()

    /// The window with the top bar, for the menu command.
    fileprivate(set) static weak var main: NSWindow?

    /// What the window fills when it's fitted (`WindowFit.area`).
    static func area(for window: NSWindow, on screen: NSRect) -> NSRect {
        let content = window.frameRect(forContentRect: NSRect(origin: .zero, size: window.contentMinSize)).size
        return WindowFit.area(visible: screen, minimum: NSSize(width: max(window.minSize.width, content.width),
                                                               height: max(window.minSize.height, content.height)))
    }

    /// `screen` is only for the self-test, to try a small one.
    static func toggle(_ window: NSWindow, on screen: NSRect? = nil) {
        guard !window.styleMask.contains(.fullScreen),
              let visible = (screen ?? (window.screen ?? NSScreen.main)?.visibleFrame).map({ area(for: window, on: $0) }) else { return }
        let next = WindowFit.next(current: window.frame, visible: visible, previous: previous.object(forKey: window)?.rectValue,
                                  fallback: Metric.windowDefault)
        if WindowFit.isFitted(next, in: visible) { previous.setObject(NSValue(rect: window.frame), forKey: window) }
        window.setFrame(next, display: true, animate: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }
}

/// The empty parts of the top bar, behind its buttons and tabs: drag to move the window,
/// double-click to fit it to the screen. SwiftUI's hidden title bar does neither on its own.
struct TitleBarArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Area() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private static var monitor: Any?

    /// Presses are caught on their way in, not in the view's `mouseDown`: once a tab has been
    /// dragged, SwiftUI's gestures keep presses on the bar to themselves and the view gets none.
    private static func watch() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
            guard let window = event.window, let frame = window.contentView?.superview else { return event }
            Area.isAsking = true
            defer { Area.isAsking = false }
            // The bar only gets what no button or tab in front of it takes.
            guard frame.hitTest(event.locationInWindow) is Area else { return event }
            if event.clickCount == 2 { WindowFitter.toggle(window) } else if event.clickCount == 1 {
                window.isMovable = true   // `WindowHoldArea` holds it still here
                window.performDrag(with: event)
            }
            return nil
        }
    }

    private final class Area: NSView {
        /// Only while a press is being placed: scrolling over the bar still scrolls the cards under it.
        static var isAsking = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            WindowFitter.main = window
            TitleBarArea.watch()
        }

        override var mouseDownCanMoveWindow: Bool { false }

        override func hitTest(_ point: NSPoint) -> NSView? { Self.isAsking ? super.hitTest(point) : nil }
    }
}
