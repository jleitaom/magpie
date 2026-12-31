import AppKit
import SwiftUI

/// The feather in the Mac's menu bar. A click opens the panel, dragging something onto it opens
/// the piles, and a right-click has Settings and Quit. On or off in Settings → General.
final class MenuBarIcon: NSObject, NSWindowDelegate, NSDraggingDestination {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private unowned let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init()
        guard let button = statusItem.button else { return }
        button.image = KitMenuBarFeather.image
        button.setAccessibilityLabel("Magpie")
        button.toolTip = "Magpie"
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseDown, .rightMouseDown])
        // The button's window passes drags to its delegate.
        button.window?.registerForDraggedTypes([.fileURL, .URL, .png, .tiff, .string])
        button.window?.delegate = self
    }

    isolated deinit { NSStatusBar.system.removeStatusItem(statusItem) }

    /// Whether macOS gave the feather a place in the menu bar, for the self-test.
    var isInMenuBar: Bool { statusItem.isVisible && statusItem.button?.window != nil && statusItem.button?.image != nil }
    /// What the panel opens under, for the self-test.
    var button: NSStatusBarButton? { statusItem.button }
    /// Whether the feather takes links, pictures, files and text, for the self-test.
    var acceptsDrops: Bool { statusItem.button?.window?.delegate === self }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true {
            model.menuBarPanel.close()
            statusItem.menu = Self.menu(for: model)
            statusItem.button?.performClick(nil)
            statusItem.menu = nil   // or a left click would open it too
        } else {
            model.menuBarPanel.toggle(under: statusItem.button)
        }
    }

    /// The right-click menu: what you rarely need.
    static func menu(for model: AppModel) -> NSMenu {
        let menu = NSMenu()
        let settings = NSMenuItem(title: "Settings…", action: #selector(AppModel.MenuTarget.settings), keyEquivalent: "")
        settings.target = model.menuTarget
        let quit = NSMenuItem(title: "Quit Magpie", action: #selector(NSApplication.terminate), keyEquivalent: "")
        quit.target = NSApp
        menu.items = [settings, .separator(), quit]
        return menu
    }

    // MARK: Dropping onto the feather

    func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        // A Block dragged out of Magpie's own Gallery is already saved.
        guard sender.draggingPasteboard.availableType(from: [.init(DropReader.ownBlock)]) == nil else { return [] }
        model.menuBarPanel.showPiles(under: statusItem.button)
        return .copy
    }

    func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        sender.draggingPasteboard.availableType(from: [.init(DropReader.ownBlock)]) == nil ? .copy : []
    }

    /// Let go on the feather itself: into the Inbox.
    func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let items = AppModel.read(sender.draggingPasteboard)
        guard !items.isEmpty else { return false }
        model.menuBarPanel.drop(items, into: nil, chosen: false)
        return true
    }
}
