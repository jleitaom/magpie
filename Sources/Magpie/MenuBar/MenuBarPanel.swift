import AppKit
import SwiftData
import SwiftUI

/// What the panel shows.
@Observable
final class MenuBarPanelState {
    enum Page { case save, piles }

    var page = Page.save
    /// What Save would save. Nil while the browser is being asked.
    var draft: QuickSaveDraft?
    /// The pile chosen for it. Nil: the Inbox.
    var pile: UUID?
    /// What was just saved from the panel, so it can be undone.
    var saved: PanelSave?
    /// How tall the list of piles may get on this screen.
    var maxHeight: CGFloat = Metric.collectionsMaxHeight
}

/// The panel under the feather. Like Quick Save, it takes the keyboard without bringing Magpie
/// forward, so you stay in the app you're in. A click anywhere else, Escape, another app or
/// another Space closes it.
final class MenuBarPanel: NSObject, NSWindowDelegate {
    let state = MenuBarPanelState()
    private var panel: NSPanel?
    private unowned let model: AppModel
    private weak var button: NSStatusBarButton?
    private var monitors: [Any] = []
    private var observers: [any NSObjectProtocol] = []
    private var isOpen = false
    /// When a press elsewhere closed it. The same press can reach the feather too, and must not open it again.
    private var pressedAwayAt: TimeInterval = 0
    private var reading: Task<Void, Never>?
    private var closing: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    var isVisible: Bool { panel?.isVisible ?? false }
    var window: NSWindow? { panel }

    // MARK: Opening

    func toggle(under button: NSStatusBarButton?) {
        if isOpen { close(); return }
        guard ProcessInfo.processInfo.systemUptime - pressedAwayAt > 0.3 else { return }
        open(under: button)
    }

    /// Opens at once, then fills in the page you're on when the browser answers.
    private func open(under button: NSStatusBarButton?) {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        show(nil, under: button)
        reading = Task {
            let draft = await QuickSaveSource.capture(frontApp: front)
            if !Task.isCancelled { state.draft = draft }
        }
    }

    func show(_ draft: QuickSaveDraft?, under button: NSStatusBarButton? = nil) {
        reset()
        state.page = .save
        state.draft = draft
        state.pile = model.collection(model.lastPile)?.uid
        present(under: button)
        panel?.makeKeyAndOrderFront(nil)
    }

    /// Something is being dragged onto the feather: the piles, to drop it on.
    func showPiles(under button: NSStatusBarButton? = nil) {
        // Back over the feather, or a second drag right after the first: keep watching this one.
        if isOpen, state.page == .piles { closeAfterDrag(); return }
        reset()
        state.page = .piles
        present(under: button)
        // Not key: the drag belongs to the app it came from.
        panel?.orderFrontRegardless()
        closeAfterDrag()
    }

    /// Nothing says that a drag ended somewhere else, so watch for the mouse button's release.
    private func closeAfterDrag() {
        guard button != nil else { return }
        closing?.cancel()
        closing = Task {
            while !Task.isCancelled, NSEvent.pressedMouseButtons & 1 != 0 { try? await Task.sleep(for: .milliseconds(150)) }
            // A drop here is still being read, and shows what it saved.
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled, state.page == .piles { close() }
        }
    }

    func close() {
        guard isOpen else { return }
        isOpen = false   // first: ordering out resigns key, which comes back here
        reset()
        panel?.orderOut(nil)
        button?.highlight(false)
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
    }

    private func reset() {
        reading?.cancel()
        closing?.cancel()
        closing = nil
        state.draft = nil
        state.pile = nil
        state.saved = nil
    }

    // MARK: Actions

    /// Saves what the panel shows into the chosen pile.
    func save() {
        guard let draft = state.draft, let item = draft.incoming else { return }
        state.saved = model.saveFromPanel([item], title: draft.title, to: state.pile)
    }

    /// Saves what was dropped, says so, and closes by itself unless the pointer is on the panel.
    /// `chosen` is false when it was let go on the feather, without picking a pile.
    func drop(_ items: [Incoming], into pile: UUID?, chosen: Bool = true) {
        closing?.cancel()
        guard let saved = model.saveFromPanel(items, title: nil, to: pile, chosen: chosen) else { close(); return }
        state.saved = saved
        state.page = .save
        closing = Task {
            repeat { try? await Task.sleep(for: .seconds(4)) }
            while !Task.isCancelled && panel?.frame.contains(NSEvent.mouseLocation) == true
            if !Task.isCancelled { close() }
        }
    }

    func undo() {
        guard let saved = state.saved else { return }
        model.undo(saved)
        state.saved = nil
        // After a drop there is no page to go back to.
        if state.draft == nil { close() }
    }

    /// Closes the panel first, so it's never in the way (or in a screenshot).
    func leave(_ action: () -> Void) {
        close()
        action()
    }

    // MARK: The window

    private func present(under button: NSStatusBarButton?) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        self.button = button
        isOpen = true
        place(panel, height: panel.frame.height)
        // Sized for what it shows now, before it's on screen, so it doesn't jump.
        panel.contentView?.layoutSubtreeIfNeeded()
        // After the click, which would clear it.
        Task { if isOpen { button?.highlight(true) } }
        guard monitors.isEmpty else { return }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            self?.pressed(at: NSEvent.mouseLocation)
        }) { monitors.append(monitor) }
        // Escape works whatever has the focus in the panel.
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            guard let self, event.keyCode == 53, event.window === self.panel else { return event }
            self.close()
            return nil
        }) { monitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] event in
            // The feather closes it itself. Other windows of Magpie count as elsewhere.
            if let self, let window = event.window, window !== self.panel, window !== self.button?.window,
               window.level < .popUpMenu { self.close() }
            return event
        }) { monitors.append(monitor) }
        observers = [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification].map { name in
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // Dragging can bring another app forward. The piles, and what a drop saved, close by themselves.
                MainActor.assumeIsolated { if self?.closing == nil { self?.close() } }
            }
        }
    }

    /// A press outside Magpie. macOS can report one on the feather here as well: that one is the feather's.
    func pressed(at point: NSPoint) {
        if let feather = button?.window?.frame, feather.insetBy(dx: -2, dy: -2).contains(point) { return }
        pressedAwayAt = ProcessInfo.processInfo.systemUptime
        close()
    }

    /// Something else took the keyboard (Spotlight, another panel).
    func windowDidResignKey(_ notification: Notification) {
        guard isOpen, button != nil, state.page == .save else { return }
        pressedAwayAt = ProcessInfo.processInfo.systemUptime
        close()
    }

    /// Under the feather, kept inside the screen. The top edge stays put as the content changes.
    private func place(_ panel: NSPanel, height: CGFloat) {
        let mouse = NSEvent.mouseLocation
        let screen = button?.window?.screen ?? NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        state.maxHeight = visible.height - Metric.barHeight * 2
        let feather = button?.window?.frame
        let width = Metric.menuBarPanelWidth
        let x = (feather?.midX ?? visible.maxX) - width / 2
        let top = min(feather?.minY ?? visible.maxY, visible.maxY) - Space.xs
        panel.setFrame(NSRect(x: min(max(x, visible.minX + Space.sm), visible.maxX - width - Space.sm), y: top - height,
                              width: width, height: height), display: true)
        panel.invalidateShadow()
    }

    private func makePanel() -> NSPanel {
        let panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: Metric.menuBarPanelWidth, height: Metric.collectionsMaxHeight),
                             styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        let view = MenuBarPanelView(panel: self) { [weak self, weak panel] height in
            guard let self, let panel, height > 0, abs(panel.frame.height - height) > 0.5 else { return }
            self.place(panel, height: height)
        }
        let hosting = NSHostingView(rootView: view.environment(model).modelContainer(model.container))
        hosting.sizingOptions = []   // `place` sizes the window
        panel.contentView = hosting
        return panel
    }

    private final class KeyPanel: NSPanel {
        override var canBecomeKey: Bool { true }
    }
}
