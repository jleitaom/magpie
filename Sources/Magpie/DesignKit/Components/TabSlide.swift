import AppKit
import SwiftUI

/// The top bar is in the title bar's band, where macOS turns any drag into moving the window.
/// For a press that starts on one of these areas the window holds still, so the drag reaches the
/// tab. It's decided again at every press, so the window can't get stuck.
struct WindowHoldArea: NSViewRepresentable {
    let id: UUID

    func makeNSView(context: Context) -> NSView { Area(id: id) }
    func updateNSView(_ nsView: NSView, context: Context) { (nsView as? Area)?.id = id }

    /// Where a tab is in its window, for the self-test's drag.
    static func frame(of id: UUID) -> (window: NSWindow, frame: NSRect)? {
        for area in areas.allObjects where area.id == id {
            if let window = area.window, !area.isHiddenOrHasHiddenAncestor { return (window, area.convert(area.bounds, to: nil)) }
        }
        return nil
    }

    private static let areas = NSHashTable<Area>.weakObjects()
    private static var monitor: Any?

    private static func watch() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
            guard let window = event.window, areas.allObjects.contains(where: { $0.window === window }) else { return event }
            let movable = event.type == .leftMouseUp || !areas.allObjects.contains {
                $0.window === window && $0.bounds.contains($0.convert(event.locationInWindow, from: nil))
            }
            if window.isMovable != movable { window.isMovable = movable }
            return event
        }
    }

    private final class Area: NSView {
        var id: UUID

        init(id: UUID) {
            self.id = id
            super.init(frame: .zero)
            WindowHoldArea.areas.add(self)
            WindowHoldArea.watch()
        }

        required init?(coder: NSCoder) { nil }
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
