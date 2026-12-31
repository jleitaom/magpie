import MagpieKit
import QuickLook
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The one window: top bar, Gallery, details panel, and the drop target around it all.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Block.createdAt, order: .reverse) private var blocks: [Block]
    @Query(sort: \BlockCollection.sortIndex) private var collections: [BlockCollection]

    var body: some View {
        @Bindable var model = model
        let searching = model.isSearching && !model.searchTerms.isEmpty
        let place = searching ? model.searchResults(model.searchQuery, in: blocks) : model.blocks(in: model.scope, from: blocks)
        // "I have 20 minutes": only what fits (S-073).
        let shown = model.fitsTwentyMinutes && !searching ? place.filter { ($0.minutes ?? .max) <= 20 } : place
        let selected = blocks.first { $0.uid == model.selection }
        let isCollection = if case .collection = model.scope { true } else { false }

        ZStack(alignment: .top) {
            Ink.window
            if model.viewMode == .sortInbox {
                SortInboxView()
            } else if model.viewMode == .luckyDip {
                LuckyDipView()
            } else if model.viewMode == .rediscover {
                RediscoverView()
            } else if searching && shown.isEmpty {
                VStack(spacing: Space.sm) {
                    Text("Nothing matches “\(model.searchQuery)”.").kitType(.display).foregroundStyle(Ink.text)
                    Text("Search looks in titles, notes, links, sites, tags and the text in images, the Archive included.")
                        .kitType(.body).foregroundStyle(Ink.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if shown.isEmpty || model.snapshotEmptyLibrary {
                EmptyGallery(isLibraryEmpty: blocks.isEmpty || model.snapshotEmptyLibrary, scopeName: scopeName)
            } else {
                // Search results keep their own order: title matches first, then newest.
                let ordered = searching ? shown : model.ordered(shown, in: model.scope)
                let totals = isCollection && !searching
                if model.viewMode == .journal {
                    JournalView(blocks: ordered)
                } else {
                    GalleryView(blocks: ordered, sortPrompt: model.scope == .inbox && !searching ? shown.count : 0,
                                videoTotal: totals ? model.videoTotal(place) : nil, priceTotal: totals ? model.priceTotal(place) : nil)
                }
            }
            TopBar(collections: collections, inboxCount: model.blocks(in: .inbox, from: blocks).count, allBlocks: blocks)
        }
        .overlay(alignment: .trailing) {
            // Only the panel slides; animating the whole window made a delete re-flow the
            // masonry with cards sliding through each other.
            ZStack {
                if let selected, model.viewMode == .gallery || model.viewMode == .journal {
                    DetailsPanel(block: selected, collections: collections)
                        .padding(.top, Metric.barHeight)
                        .padding([.trailing, .bottom], Space.lg)
                        .transition(reduceMotion ? .identity : .move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : Motion.panel, value: model.selection == nil)
        }
        .overlay(alignment: .bottom) {
            // The hint is for a new library: gone once a few blocks are in, and on empty screens,
            // whose headline already says it. Messages still show here.
            if model.viewMode == .gallery {
                BottomHint(showsHint: selected == nil && !shown.isEmpty && !model.snapshotEmptyLibrary
                           && DropHint.shows(blockCount: blocks.count))
            }
        }
        .overlay {
            if model.isDropTargeted {
                RoundedRectangle(cornerRadius: Metric.radiusPanel, style: .continuous)
                    .strokeBorder(Ink.accentText, style: StrokeStyle(lineWidth: Metric.dropLine, dash: Metric.dropDash))
                    .padding(Space.sm)
                    .overlay { Text("Drop to save").kitType(.heading).foregroundStyle(Ink.accentText) }
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: DropReader.types, isTargeted: $model.isDropTargeted) { providers in
            DropReader.read(providers, into: model)
            return true
        }
        .ignoresSafeArea()
        .quickLookPreview($model.quickLookURL)
        .sheet(item: $model.bookmarkImport) { plan in ImportSheet(plan: plan).environment(model) }
        .sheet(item: $model.pictureChoice) { choice in PictureChooser(choice: choice).environment(model) }
        .collectionDeleteAlert(when: !model.showsCollections)
        .tagPrompts(when: !model.showsCollections)
        .task {
            // The menu bar icon works with this window closed, so it keeps how to open both.
            model.openMainWindow = { openWindow(id: "main") }
            model.openSettingsWindow = { openSettings() }
            model.start()
            SeedData.insertIfRequested(into: model)
            SelfTest.runIfRequested(model: model)
            Snapshot.runIfRequested(model: model, openSettings: openSettings)
        }
    }

    private var scopeName: String {
        switch model.scope {
        case .all: "Magpie"
        case .inbox: "your Inbox"
        case .collection(let uid): collections.first { $0.uid == uid }?.name ?? "this pile"
        case .tag(let uid): model.tag(uid).map { "#\($0.name)" } ?? "this tag"
        case .archive: "the Archive"
        }
    }
}

// MARK: - Top bar

struct TopBar: View {
    let collections: [BlockCollection]
    let inboxCount: Int
    var allBlocks: [Block] = []
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Each pinned tab's width, and the drag in progress. Kept here, not in the tabs, because
    /// `ViewThatFits` builds and drops copies of the bar.
    @State private var tabWidths: [UUID: CGFloat] = [:]
    @State private var slide: Slide?
    @GestureState private var isPressing = false

    /// A pinned tab being dragged along the bar (S-080).
    private struct Slide {
        let uid: UUID
        let order: [UUID]
        let drag: TabDrag
        var offset: CGFloat = 0
        var target: Int
        var isSettling = false
    }

    /// The right-hand controls' width, mirrored on the left so the pill stays centered.
    private let sideWidth = Metric.barSideWidth

    var body: some View {
        @Bindable var model = model
        HStack(spacing: Space.md) {
            // Empty, as wide as the right-hand controls, so the pill stays centered. In a narrow
            // window it gives way, down to the traffic lights, so more tabs fit and nothing is cut off.
            Color.clear
                .frame(minWidth: Metric.trafficLights.x + Metric.trafficLightSpacing * 3, maxWidth: sideWidth)
                .layoutPriority(1)
            Spacer(minLength: 0)
            Group {
                if model.isSearching {
                    let count = model.searchTerms.isEmpty ? 0 : model.searchResults(model.searchQuery, in: allBlocks).count
                    KitSearchField(text: $model.searchQuery, results: count) { model.endSearch() }
                } else {
                    ViewThatFits(in: .horizontal) {
                        pill(maxPins: 5)
                        pill(maxPins: 3)
                        pill(maxPins: 1)
                        pill(maxPins: 0)
                    }
                }
            }
            .popover(isPresented: $model.showsCollections, arrowEdge: .bottom) {
                CollectionsPopover()
                    .environment(model)
                    .onDisappear { model.renamingCollection = nil }
                    .kitPopover()
            }
            .layoutPriority(2)
            Spacer(minLength: 0)
            RightControls().frame(width: sideWidth, alignment: .trailing)
        }
        .padding(.horizontal, Space.lg)
        .frame(height: Metric.barHeight)
        .background(TitleBarArea())
        // The window never moves by itself from the bar; `TitleBarArea` moves it. The area starts
        // below the bar, so it's in force before the pointer gets to a tab, and leaves out the
        // traffic lights, whose green button tiles the window.
        .background(alignment: .topTrailing) {
            WindowHoldArea()
                .frame(height: Metric.barHeight + Metric.holdMargin)
                .padding(.leading, Metric.trafficLights.x + Metric.trafficLightSpacing * 3)
        }
        // Also when the gesture is cancelled, so a tab never stays lifted.
        .onChange(of: isPressing) { _, pressing in if !pressing { settle() } }
    }

    // MARK: Dragging a pinned tab

    private func follow(_ uid: UUID, in order: [UUID], translation: CGFloat) {
        if slide?.isSettling == true { land() }   // grabbed again before the last one settled
        if slide == nil {
            guard let index = order.firstIndex(of: uid),
                  let drag = TabDrag(widths: order.map { Double(tabWidths[$0] ?? 0) }, gap: Metric.tabGap, moving: index) else { return }
            slide = Slide(uid: uid, order: order, drag: drag, target: index)
        }
        guard var next = slide, next.uid == uid else { return }
        next.offset = next.drag.travel(for: translation)
        next.target = next.drag.target(for: translation)
        slide = next
    }

    /// Let go: the tab springs into the gap, then the new order is saved.
    private func settle() {
        guard let current = slide, !current.isSettling else { return }
        slide?.isSettling = true
        guard !reduceMotion else { land(); return }
        withAnimation(Motion.panel, completionCriteria: .logicallyComplete) {
            slide?.offset = current.drag.restingOffset(at: current.target)
        } completion: {
            if slide?.uid == current.uid, slide?.isSettling == true { land() }
        }
    }

    /// The saved order puts every tab where it already looks to be, so nothing moves.
    private func land() {
        guard let done = slide else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            slide = nil
            _ = model.movePin(done.uid, onto: done.order[done.target])
        }
    }

    private func offset(of uid: UUID) -> CGFloat {
        guard let slide, let index = slide.order.firstIndex(of: uid) else { return 0 }
        return uid == slide.uid ? slide.offset : slide.drag.shift(of: index, target: slide.target)
    }

    private func pill(maxPins: Int) -> some View {
        let pinned = Array(collections.filter(\.isPinned).sorted { $0.pinIndex < $1.pinIndex }.prefix(maxPins))
        var shownIDs = Set(pinned.map(\.uid))
        var extra: BlockCollection?
        let shown = shownScope
        if case .collection(let uid) = shown, !shownIDs.contains(uid) {
            extra = collections.first { $0.uid == uid }
            if let extra { shownIDs.insert(extra.uid) }
        }
        let hidden = collections.count - shownIDs.count
        return KitPillBar {
            tab("All", scope: .all)
            tab("Inbox", scope: .inbox, count: inboxCount)
            // Between the dividers: the piles you arrange. What's outside them stays put.
            if !pinned.isEmpty {
                KitBarDivider()
                ForEach(pinned) { pinnedTab($0, in: pinned.map(\.uid)) }
            }
            KitBarDivider()
            if let extra { collectionTab(extra) }
            if shown == .archive {
                tab(model.placeName(shown), scope: shown)
            }
            if case .tag(let uid) = shown, let tag = model.tag(uid) {
                tab("# \(tag.name)", scope: .tag(tag.uid))
                    .contextMenu { TagMenu(tag: tag) }
            }
            Button { model.showsCollections.toggle() } label: {
                HStack(spacing: Metric.inlineGap) {
                    Text(hidden > 0 ? "\(hidden) more" : "Piles")
                    KitIconView(icon: .chevronDown, size: Metric.chevron)
                }
            }
            .buttonStyle(KitTabStyle(isSelected: false))
            .help("All piles (⌘K)")
        }
    }

    /// A pinned pile's tab: drag it along the bar to rearrange. All, Inbox and passing tabs stay put.
    private func pinnedTab(_ target: BlockCollection, in order: [UUID]) -> some View {
        let uid = target.uid
        let lifted = slide?.uid == uid
        return collectionTab(target, isLifted: lifted)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { tabWidths[uid] = $0 }
            .background(WindowHoldArea(id: uid))
            .kitTabSlide(offset(of: uid), isLifted: lifted, reduceMotion: reduceMotion)
            .pointerStyle(order.count > 1 ? (lifted ? .grabActive : .grabIdle) : nil)
            .highPriorityGesture(DragGesture(minimumDistance: Metric.tabDragStart, coordinateSpace: .global)
                .updating($isPressing) { _, pressing, _ in pressing = true }
                .onChanged { follow(uid, in: order, translation: $0.translation.width) },
                                 isEnabled: model.renamingCollection != uid)
    }

    @ViewBuilder
    private func collectionTab(_ target: BlockCollection, isLifted: Bool = false) -> some View {
        if model.renamingCollection == target.uid, !model.showsCollections {
            KitTabField(initial: target.name,
                        onCommit: { model.rename(target, to: $0) },
                        onCancel: { model.renamingCollection = nil })
        } else {
            tab(target.name, scope: .collection(target.uid), isLifted: isLifted)
                .contextMenu { CollectionMenu(target: target) }
        }
    }

    private func tab(_ title: String, scope: Scope, count: Int? = nil, isLifted: Bool = false) -> some View {
        Button(title) {
            model.scope = scope
            model.endSearch()
            if model.viewMode != .gallery && model.viewMode != .journal { model.show(.gallery) }
            model.selection = nil
        }
        .buttonStyle(KitTabStyle(isSelected: shownScope == scope, count: count, isLifted: isLifted))
    }

    /// The place the window is working on, which is the tab to highlight: the Inbox while
    /// sorting it, Lucky Dip's source (All for Everything), All in Rediscover, else the open place.
    private var shownScope: Scope {
        switch model.viewMode {
        case .sortInbox: .inbox
        case .luckyDip: model.dipCollection.map { .collection($0) } ?? .all
        case .rediscover: .all
        case .gallery, .journal: model.scope
        }
    }
}

private struct RightControls: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        HStack(spacing: Space.sm) {
            // Sort comes first, so Search stays where it is in the views that have no Sort.
            if (model.viewMode == .gallery || model.viewMode == .journal) && !model.isSearching {
                let order = model.order(for: model.scope)
                Button { model.showsSortMenu.toggle() } label: {
                    HStack(spacing: Metric.inlineGap) {
                        KitIconView(icon: .sort, size: Metric.iconSmall)
                        Text(order.label)
                    }
                }
                .buttonStyle(.kit(.secondary))
                .help("Sort \(model.placeName(model.scope)) (View → Sort By)")
                .accessibilityLabel("Sort: \(order.title)")
                .popover(isPresented: $model.showsSortMenu, arrowEdge: .bottom) {
                    SortMenu().environment(model).kitPopover()
                }
            }
            if !model.isSearching {
                Button { model.startSearch() } label: { KitIconView(icon: .search) }
                    .buttonStyle(.kit(.secondary))
                    .help("Search everything (⌘F)")
                    .accessibilityLabel("Search")
            }
            KitSegmentTrack {
                ForEach(ViewMode.switcher) { mode in
                    Button { model.show(mode) } label: { KitIconView(icon: mode.icon) }
                        .buttonStyle(KitSegmentStyle(isSelected: model.viewMode == mode))
                        .disabled(!mode.isAvailable)
                        .help(mode.isAvailable ? "\(mode.title) (\(mode.shortcutLabel))" : "\(mode.title) — coming soon")
                        .accessibilityLabel(mode.title)
                }
            }
            Button { model.showsNewMenu.toggle() } label: { KitIconView(icon: .add) }
                .buttonStyle(KitRoundButtonStyle())
                .help("New block")
                .accessibilityLabel("New block")
                .popover(isPresented: $model.showsNewMenu, arrowEdge: .bottom) {
                    NewBlockMenu { model.showsNewMenu = false }.environment(model).kitPopover()
                }
        }
    }
}

/// The Sort button's menu: each order with a hint, the current one checked (S-065).
private struct SortMenu: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let current = model.order(for: model.scope)
        VStack(alignment: .leading, spacing: 0) {
            Text("Sort \(model.placeName(model.scope)) by").kitType(.meta).foregroundStyle(Ink.secondary)
                .padding(.horizontal, Metric.rowInset).padding(.vertical, Space.sm)
            ForEach(BlockOrder.allCases) { order in
                Button(order.title) {
                    model.setOrder(order, for: model.scope)
                    model.showsSortMenu = false
                }
                .buttonStyle(KitOptionRowStyle(hint: order.hint, isSelected: order == current))
            }
            Text("Each pile remembers its own order.")
                .kitType(.meta).foregroundStyle(Ink.secondary)
                .padding(Metric.rowInset)
        }
        .padding(Metric.popoverPadding)
        .frame(width: Metric.popoverWidth)
    }
}

private struct NewBlockMenu: View {
    let dismiss: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("New block").kitType(.meta).foregroundStyle(Ink.secondary)
                .padding(.horizontal, Metric.rowInset).padding(.vertical, Space.sm)
            row("Note", swatch: Ink.noteLabel, shortcut: "⌘N") { model.addNote() }
            row("Checklist", swatch: Ink.accentText, shortcut: "⇧⌘N") { model.addChecklist() }
            row("Paste from clipboard", swatch: Ink.tertiary, shortcut: "⇧⌘V") { model.paste() }
            Text("Or drop links, images, files and text anywhere in the window.")
                .kitType(.meta).foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Metric.rowInset)
        }
        .padding(Metric.popoverPadding)
        .frame(width: Metric.popoverWidth)
    }

    private func row(_ title: String, swatch: Color, shortcut: String, action: @escaping () -> Void) -> some View {
        Button(title) {
            dismiss()
            action()
        }
        .buttonStyle(KitMenuRowStyle(swatch: swatch, shortcut: shortcut))
    }
}

// MARK: - Bottom hint and messages

private struct BottomHint: View {
    let showsHint: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let toast = model.toast {
                Text(toast)
                    .kitType(.label)
                    .foregroundStyle(Ink.onChosen)
                    .padding(.horizontal, Space.lg)
                    .frame(height: Metric.control + Space.sm)
                    .background(Capsule().fill(Ink.chosen))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityAddTraits(.updatesFrequently)
            } else if showsHint {
                HStack(spacing: Space.md) {
                    Text("Drop anything to make a block").kitType(.label).foregroundStyle(Ink.text)
                    Text("⇧⌘V").kitType(.mono).foregroundStyle(Ink.secondary)
                        .padding(.horizontal, Space.sm).padding(.vertical, Space.xs)
                        .background(RoundedRectangle(cornerRadius: Metric.radiusBadge).fill(Ink.control))
                }
                .padding(.leading, Space.lg).padding(.trailing, Space.sm)
                .frame(height: Metric.control + Space.sm)
                .background(Capsule().fill(Ink.surface))
                .overlay(Capsule().strokeBorder(Ink.hairline))
                .shadow(color: Ink.shadow, radius: Metric.barShadowRadius, y: Metric.barShadowY)
            }
        }
        .padding(.bottom, Space.lg + Space.xs)
        .animation(Motion.hover, value: model.toast)
    }
}

/// What an empty place says, and what to do next (S-052). Display title, secondary text, and buttons.
private struct EmptyGallery: View {
    let isLibraryEmpty: Bool
    let scopeName: String
    @Environment(AppModel.self) private var model

    var body: some View {
        let state = message
        VStack(spacing: Space.md) {
            Text(state.title).kitType(.display).foregroundStyle(Ink.text).multilineTextAlignment(.center)
            Text(state.detail)
                .kitType(.body).foregroundStyle(Ink.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: Metric.celebrationWidth)
            HStack(spacing: Space.sm) {
                ForEach(Array(state.actions.enumerated()), id: \.offset) { index, action in
                    Button(action.0, action: action.1).buttonStyle(.kit(index == 0 ? .primary : .secondary))
                }
            }
            .padding(.top, Space.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var quickSave: String {
        model.quickSaveShortcut == .off ? "" : ", or press \(model.quickSaveShortcut.label) anywhere to save"
    }

    private var message: (title: String, detail: String, actions: [(String, () -> Void)]) {
        if isLibraryEmpty {
            return ("Drop anything here\(quickSave).",
                    "Links, pictures, files and text: drag them into this window, onto the Dock icon, or copy one and press ⇧⌘V. Already have bookmarks? Bring them in.",
                    [("Paste from clipboard", { model.paste() }), ("Import bookmarks…", { model.chooseBookmarksFile() }),
                     ("New note", { model.addNote() })])
        }
        if model.fitsTwentyMinutes {
            return ("Nothing fits in 20 minutes.", "Everything here takes longer, or its length isn’t known.",
                    [("Show everything", { model.fitsTwentyMinutes = false })])
        }
        switch model.scope {
        case .inbox:
            return ("Inbox zero.", "Everything you’ve saved has a place. New saves land here first.",
                    [("Rediscover old saves", { model.show(.rediscover) }), ("Back to All", { model.scope = .all })])
        case .collection(let uid):
            let name = model.collection(uid)?.name ?? "this pile"
            return ("Nothing in \(name) yet.",
                    "Paste or drop something while it’s open, choose Move to in a card’s menu, or pick it in Quick Save.",
                    [("Paste from clipboard", { model.paste() }), ("New note", { model.addNote() })])
        case .tag(let uid):
            return ("Nothing tagged #\(model.tag(uid)?.name ?? "").",
                    "Tag a block from its details panel, or select a card and press T.",
                    [("Back to All", { model.scope = .all })])
        case .archive:
            return ("Nothing archived.",
                    "Archive blocks you’re done with (⇧⌘A). They leave your piles, and search still finds them.",
                    [("Back to All", { model.scope = .all })])
        case .all:
            return ("Nothing in \(scopeName) yet.", "Drop something here\(quickSave).",
                    [("Paste from clipboard", { model.paste() })])
        }
    }
}

// MARK: - Dropping things in

/// Reads dropped items into plain values and saves them. Each callback is `@Sendable`,
/// so it never runs main-actor code on the item provider's background queue.
enum DropReader {
    static let types: [UTType] = [.fileURL, .url, .image, .plainText]
    /// What a Block dragged out of the Gallery carries.
    static let ownBlock = UTType.magpieBlock.identifier

    static func read(_ providers: [NSItemProvider], into model: AppModel) {
        for provider in providers { load(provider) { if let item = $0 { model.save(item); model.rememberOpenPile() } } }
    }

    /// Reads them all, then hands them over together, in the order they were dropped.
    static func read(_ providers: [NSItemProvider], then done: @escaping @MainActor ([Incoming]) -> Void) {
        let batch = Batch(waiting: providers.count)
        for (index, provider) in providers.enumerated() {
            load(provider) { item in
                batch.items[index] = item
                batch.waiting -= 1
                if batch.waiting == 0 { done(batch.items.sorted { $0.key < $1.key }.map(\.value)) }
            }
        }
    }

    private final class Batch {
        var waiting: Int
        var items: [Int: Incoming] = [:]
        init(waiting: Int) { self.waiting = waiting }
    }

    /// Calls back once, with nil when there's nothing Magpie can save.
    private static func load(_ provider: NSItemProvider, done: @escaping @MainActor (Incoming?) -> Void) {
        let deliver: @Sendable (Incoming?) -> Void = { item in Task { @MainActor in done(item) } }
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in deliver(url.map { .file($0) }) }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in deliver(url.map { $0.isFileURL ? .file($0) : .web($0) }) }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { @Sendable data, _ in
                deliver(data.map { .image($0, name: nil) })
            }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            _ = provider.loadObject(ofClass: String.self) { @Sendable text, _ in deliver(text.map { .text($0) }) }
        } else {
            deliver(nil)
        }
    }
}
