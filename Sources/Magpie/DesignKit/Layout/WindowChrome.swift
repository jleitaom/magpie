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

    static func toggle(_ window: NSWindow) {
        guard !window.styleMask.contains(.fullScreen), let visible = (window.screen ?? NSScreen.main)?.visibleFrame else { return }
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

    private final class Area: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { WindowFitter.main = window }
        }

        /// This view starts the drag itself, so it also gets to see the double-click.
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        /// Only for clicks: scrolling over the bar still scrolls the cards under it.
        override func hitTest(_ point: NSPoint) -> NSView? {
            switch NSApp.currentEvent?.type {
            case .leftMouseDown, .leftMouseUp, .leftMouseDragged: super.hitTest(point)
            default: nil
            }
        }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            if event.clickCount == 2 { WindowFitter.toggle(window) } else if event.clickCount == 1 { window.performDrag(with: event) }
        }
    }
}
