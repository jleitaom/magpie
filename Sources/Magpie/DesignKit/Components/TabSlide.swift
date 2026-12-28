import AppKit
import SwiftUI

/// Where a drag never moves the window by itself: around the top bar. The bar is in the title
/// bar's band, where macOS turns any drag into moving the window, and it decides that before the
/// app hears about the press. So the window is made to hold still as soon as the pointer is over
/// one of these areas, and let go when it leaves.
///
/// Not a window that never moves by itself: macOS then turns off Window → Move & Resize for it.
struct WindowHoldArea: NSViewRepresentable {
    /// The tab it's behind, for the self-test. Nil for the whole bar.
    var id: UUID?

    func makeNSView(context: Context) -> NSView { Area(id: id) }
    func updateNSView(_ nsView: NSView, context: Context) { (nsView as? Area)?.id = id }

    /// Where a tab is in its window, for the self-test's drag.
    static func frame(of id: UUID) -> (window: NSWindow, frame: NSRect)? {
        for area in areas.allObjects where area.id == id {
            if let window = area.window, !area.isHiddenOrHasHiddenAncestor { return (window, area.convert(area.bounds, to: nil)) }
        }
        return nil
    }

    /// Asked of the areas themselves each time, so a tab or a bar that went away can't leave the
    /// window stuck.
    static func holds(_ window: NSWindow, pointer: NSPoint) -> Bool {
        areas.allObjects.contains { $0.window === window && $0.bounds.contains($0.convert(pointer, from: nil)) }
    }

    private static func hold(_ window: NSWindow, pointer: NSPoint) {
        let movable = !holds(window, pointer: pointer)
        if window.isMovable != movable { window.isMovable = movable }
    }

    private static let areas = NSHashTable<Area>.weakObjects()
    private static var monitor: Any?

    /// Presses and releases too: the tabs under the pointer can change while it stays where it is.
    private static func watch() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
            if let window = event.window, areas.allObjects.contains(where: { $0.window === window }) {
                hold(window, pointer: event.locationInWindow)
            }
            return event
        }
    }

    private final class Area: NSView {
        var id: UUID?

        init(id: UUID?) {
            self.id = id
            super.init(frame: .zero)
            WindowHoldArea.areas.add(self)
            WindowHoldArea.watch()
        }

        required init?(coder: NSCoder) { nil }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
            pointerMoved()   // it may have appeared under the pointer
        }

        override func mouseEntered(with event: NSEvent) { pointerMoved() }
        override func mouseExited(with event: NSEvent) { pointerMoved() }

        /// Not during a drag: a tab slides out from under the pointer, and the window must still hold.
        private func pointerMoved() {
            guard let window, NSEvent.pressedMouseButtons == 0 else { return }
            WindowHoldArea.hold(window, pointer: window.mouseLocationOutsideOfEventStream)
        }

        /// Only marks the place. The tab in front takes the clicks.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

extension View {
    /// A tab in a row being rearranged. The lifted one follows the pointer, above the others; the
    /// others spring aside.
    func kitTabSlide(_ offset: CGFloat, isLifted: Bool, reduceMotion: Bool) -> some View {
        self.offset(x: offset) // grid: ok follows the pointer
            .animation(isLifted || reduceMotion ? nil : Motion.panel, value: offset)
            .zIndex(isLifted ? 1 : 0)
    }
}
