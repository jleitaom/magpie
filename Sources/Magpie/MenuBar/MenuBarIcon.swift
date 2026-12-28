import AppKit
import MagpieKit
import SwiftData

/// The feather in the Mac's menu bar and its menu: save something, reach the newest Blocks, or
/// jump to a view, from any app and with Magpie's window closed. On or off in Settings → General.
final class MenuBarIcon: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private unowned let model: AppModel
    /// How many of the newest Blocks the menu lists.
    static let recentCount = 5

    init(model: AppModel) {
        self.model = model
        super.init()
        statusItem.button?.image = KitMenuBarFeather.image
        statusItem.button?.setAccessibilityLabel("Magpie")
        statusItem.button?.toolTip = "Magpie"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    isolated deinit { NSStatusBar.system.removeStatusItem(statusItem) }

    /// Whether macOS gave the feather a place in the menu bar, for the self-test.
    var isInMenuBar: Bool { statusItem.isVisible && statusItem.button?.window != nil && statusItem.button?.image != nil }

    /// Built each time it opens, so the counts and the newest Blocks are current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items = Self.items(for: model)
    }

    static func items(for model: AppModel) -> [NSMenuItem] {
        let quickSave = item("Quick Save…") { model.quickSavePanel.open() }
        show(model.quickSaveShortcut, on: quickSave)
        let screenshot = item("Save Screenshot…") { model.takeScreenshot() }
        if model.screenshotShortcutOn {
            screenshot.keyEquivalent = "s"
            screenshot.keyEquivalentModifierMask = [.control, .option]
        }
        var items: [NSMenuItem] = [quickSave, screenshot, item("New Note") { model.front { model.addNote() } }]

        let recent = newest(in: model)
        if !recent.isEmpty {
            items += [.separator(), .sectionHeader(title: "Newest")]
            items += recent.map { block in
                let uid = block.uid
                let row = item(shortened(block.title), block: uid) {
                    guard let block = model.block(uid) else { return }
                    // A page opens in the browser. A note or picture opens in Magpie, with its details.
                    if block.url != nil { model.open(block) } else { model.front { show(block, in: model) } }
                }
                row.toolTip = block.title
                return row
            }
        }

        let inbox = model.inboxUIDs.count, waiting = model.rediscoverWaiting
        items += [
            .separator(),
            item(inbox > 0 ? "Sort Inbox (\(inbox))" : "Sort Inbox") { model.front { model.show(.sortInbox) } },
            item("Lucky Dip") { model.front { model.show(.luckyDip) } },
            item(waiting > 0 ? "Rediscover (\(waiting))" : "Rediscover") { model.front { model.show(.rediscover) } },
            .separator(),
            item("Open Magpie") { model.front() },
            item("Settings…") { NSApp.activate(); model.openSettingsWindow() },
            .separator(),
            item("Quit Magpie") { NSApp.terminate(nil) },
        ]
        return items
    }

    private static func newest(in model: AppModel) -> [Block] {
        let archived = BlockStatus.archived.rawValue
        var newest = FetchDescriptor<Block>(predicate: #Predicate { $0.statusRaw != archived },
                                            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        newest.fetchLimit = recentCount
        return (try? model.context.fetch(newest)) ?? []
    }

    private static func show(_ block: Block, in model: AppModel) {
        model.endSearch()
        model.scope = .all
        model.show(.gallery)
        model.selection = block.uid
    }

    /// Long page titles would make the menu as wide as the screen.
    private static func shortened(_ title: String) -> String {
        title.count > 44 ? title.prefix(42).trimmingCharacters(in: .whitespaces) + "…" : title
    }

    /// What a menu item runs. The item keeps it as its represented object, since a menu item
    /// doesn't hold on to its target.
    final class Action: NSObject {
        let block: UUID?
        private let run: () -> Void

        init(block: UUID?, run: @escaping () -> Void) {
            self.block = block
            self.run = run
        }

        @objc func choose() { run() }
    }

    private static func item(_ title: String, block: UUID? = nil, run: @escaping () -> Void) -> NSMenuItem {
        let action = Action(block: block, run: run)
        let item = NSMenuItem(title: title, action: #selector(Action.choose), keyEquivalent: "")
        item.target = action
        item.representedObject = action
        return item
    }

    /// Shows the global Quick Save keys beside the item.
    private static func show(_ shortcut: QuickSaveShortcut, on item: NSMenuItem) {
        switch shortcut {
        case .controlOptionSpace: item.keyEquivalent = " "; item.keyEquivalentModifierMask = [.control, .option]
        case .controlOptionM: item.keyEquivalent = "m"; item.keyEquivalentModifierMask = [.control, .option]
        case .optionCommandSpace: item.keyEquivalent = " "; item.keyEquivalentModifierMask = [.option, .command]
        case .off: break
        }
    }
}
