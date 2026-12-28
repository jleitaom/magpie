import MagpieKit
import SwiftData
import SwiftUI

/// The panel's content: save the page you're on, the newest Blocks, and the way back to Magpie.
/// While something is dragged onto the feather, it's the list of piles instead.
struct MenuBarPanelView: View {
    let panel: MenuBarPanel
    let onHeight: (CGFloat) -> Void

    var body: some View {
        Group {
            switch panel.state.page {
            case .save: MenuBarSavePage(panel: panel)
            case .piles: MenuBarPilesPage(panel: panel)
            }
        }
        .padding(Space.md)
        .frame(width: Metric.menuBarPanelWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(RoundedRectangle(cornerRadius: Metric.radiusPanel, style: .continuous).fill(Ink.surface))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusPanel, style: .continuous).strokeBorder(Ink.edge))
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { onHeight($0) }
        .frame(maxHeight: .infinity, alignment: .top)
        .kitScene()
        .onExitCommand { panel.close() }
    }
}

private enum PanelQuery {
    static var newest: FetchDescriptor<Block> {
        let archived = BlockStatus.archived.rawValue
        var descriptor = FetchDescriptor<Block>(predicate: #Predicate { $0.statusRaw != archived },
                                                sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 3
        return descriptor
    }

    static var inbox: FetchDescriptor<Block> {
        let inbox = BlockStatus.inbox.rawValue
        return FetchDescriptor<Block>(predicate: #Predicate { $0.statusRaw == inbox })
    }
}

private struct MenuBarSavePage: View {
    let panel: MenuBarPanel
    @Environment(AppModel.self) private var model
    @Query(PanelQuery.newest) private var newest: [Block]
    @Query(PanelQuery.inbox) private var inbox: [Block]

    var body: some View {
        let recent = newest.filter { !$0.isGone }
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: Space.xs) {
                Text("Save this").kitType(.heading).foregroundStyle(Ink.text)
                Spacer()
                Button { panel.leave { model.takeScreenshot() } } label: { KitIconView(icon: .screenshot) }
                    .help("Save a screenshot").accessibilityLabel("Save a screenshot")
                Button { panel.leave { model.front { model.addNote() } } } label: { KitIconView(icon: .note) }
                    .help("New note").accessibilityLabel("New note")
            }
            .buttonStyle(KitIconButtonStyle())
            .padding(.leading, Space.sm)

            if let saved = panel.state.saved {
                MenuBarSavedCard(saved: saved) { panel.undo() }
            } else {
                MenuBarDraftCard(panel: panel)
            }

            if !recent.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Newest").kitType(.meta).foregroundStyle(Ink.secondary)
                        .padding(.horizontal, Space.sm).padding(.bottom, Space.xs)
                    ForEach(recent, id: \.uid) { block in
                        Button(block.title.isEmpty ? "Untitled" : block.title) { panel.leave { model.openFromPanel(block) } }
                            .buttonStyle(KitBlockRowStyle(detail: block.badge ?? (block.siteName.isEmpty ? block.kind.label : block.siteName), mark: .init(block)))
                    }
                }
            }

            Rectangle().fill(Ink.hairline).frame(height: 1).padding(.horizontal, Space.sm)

            HStack(spacing: Space.xs) {
                Button { panel.leave { model.front { model.show(.sortInbox) } } } label: {
                    HStack(spacing: Metric.inlineGap) {
                        Text("Sort Inbox")
                        if !inbox.isEmpty { Text("\(inbox.count)").kitType(.labelStrong).foregroundStyle(Ink.accentText) }
                    }
                }
                .buttonStyle(.kit(.ghost))
                Spacer()
                Button { panel.leave { model.front { model.show(.luckyDip) } } } label: { KitIconView(icon: .luckyDip) }
                    .buttonStyle(KitIconButtonStyle())
                    .help("Lucky Dip").accessibilityLabel("Lucky Dip")
                Button("Open Magpie") { panel.leave { model.front() } }.buttonStyle(.kit(.secondary))
            }
        }
    }
}

/// What would be saved, the pile it goes to, and Save.
private struct MenuBarDraftCard: View {
    let panel: MenuBarPanel
    @Environment(AppModel.self) private var model

    var body: some View {
        let draft = panel.state.draft
        let empty = draft?.content == .nothing
        let fromPage = draft?.source.hasPrefix("From") ?? true
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: Space.md) {
                KitBlockMark(mark: mark(draft))
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.map { empty ? "Nothing to save yet" : $0.title } ?? "Looking…")
                        .kitType(.labelStrong).foregroundStyle(Ink.text).lineLimit(1)
                    Text(empty && fromPage == false && draft?.source == QuickSaveSource.emptyClipboard
                         ? "Open a page in your browser, or copy something." : draft?.source ?? "Reading the page you’re on")
                        .kitType(.meta).foregroundStyle(Ink.secondary).lineLimit(4).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: Space.sm) {
                Menu {
                    Button("Inbox") { panel.state.pile = nil }
                    Divider()
                    ForEach(model.collectionTree, id: \.collection.uid) { row in
                        Button(String(repeating: "   ", count: row.depth) + row.collection.name) { panel.state.pile = row.collection.uid }
                    }
                } label: {
                    Text(Self.short(model.collection(panel.state.pile)?.name ?? "Inbox"))
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.kit(.secondary, menu: true))
                .fixedSize()
                .accessibilityLabel("Save to")
                Spacer(minLength: 0)
                Button("Save") { panel.save() }
                    .buttonStyle(.kit())
                    .keyboardShortcut(.defaultAction)
                    .disabled(draft == nil || empty)
            }
        }
        .padding(Space.md)
        .background(RoundedRectangle(cornerRadius: Metric.radiusCard, style: .continuous).fill(Ink.window))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusCard, style: .continuous).strokeBorder(Ink.hairline))
    }

    /// The menu button doesn't shrink, so a long pile name is cut to leave room for Save.
    private static func short(_ name: String) -> String {
        name.count > 20 ? name.prefix(18).trimmingCharacters(in: .whitespaces) + "…" : name
    }

    private func mark(_ draft: QuickSaveDraft?) -> KitBlockMark.Mark {
        switch draft?.content {
        case .image(let data): NSImage(data: data).map(KitBlockMark.Mark.image) ?? .icon(.screenshot)
        case .text: .icon(.note)
        default: .icon(.link)
        }
    }
}

private struct MenuBarSavedCard: View {
    let saved: PanelSave
    let undo: () -> Void

    var body: some View {
        HStack(spacing: Space.md) {
            KitIconView(icon: .check).foregroundStyle(Ink.accentText)
            VStack(alignment: .leading, spacing: 2) {
                Text(saved.message).kitType(.labelStrong).foregroundStyle(Ink.text).lineLimit(1)
                Text(saved.title).kitType(.meta).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button("Undo", action: undo).buttonStyle(.kit(.ghost)).keyboardShortcut("z", modifiers: .command)
        }
        .padding(Space.md)
        .background(RoundedRectangle(cornerRadius: Metric.radiusCard, style: .continuous).fill(Ink.suggest))
        .accessibilityElement(children: .contain)
    }
}

/// The piles to drop on: the Inbox, then pinned piles, then the rest.
private struct MenuBarPilesPage: View {
    let panel: MenuBarPanel
    @Environment(AppModel.self) private var model

    var body: some View {
        let pinned = model.pinnedCollections
        let pinnedIDs = Set(pinned.map(\.uid))
        let piles = pinned + model.collectionTree.map(\.collection).filter { !pinnedIDs.contains($0.uid) }
        VStack(alignment: .leading, spacing: Space.sm) {
            Text("Drop to save").kitType(.heading).foregroundStyle(Ink.text)
                .padding(.horizontal, Space.sm).padding(.top, Space.xs)
            ScrollView {
                VStack(spacing: 2) {
                    MenuBarPileRow(panel: panel, name: "Inbox", parent: nil, color: Ink.tertiary, pile: nil)
                    ForEach(piles, id: \.uid) { pile in
                        MenuBarPileRow(panel: panel, name: pile.name, parent: pile.parent?.name,
                                       color: Ink.swatch(UInt32(truncatingIfNeeded: pile.colorHex)), pile: pile.uid)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(CGFloat(piles.count + 1) * (Metric.menuRowHeight + 2), panel.state.maxHeight))
        }
    }
}

private struct MenuBarPileRow: View {
    let panel: MenuBarPanel
    let name: String
    let parent: String?
    let color: Color
    let pile: UUID?
    @State private var isTargeted = false

    var body: some View {
        KitDropRow(name: name, detail: parent, swatch: color, isTargeted: isTargeted)
            .onDrop(of: DropReader.types, isTargeted: $isTargeted) { providers in
                DropReader.read(providers) { panel.drop($0, into: pile) }
                return true
            }
    }
}

extension KitBlockMark.Mark {
    init(_ block: Block) {
        if let data = block.thumbnail, let image = ThumbnailCache.image(for: block.uid, data: data) {
            self = .image(image)
        } else {
            self = .icon(block.kind == .note || block.kind == .checklist ? .note : .link)
        }
    }
}
