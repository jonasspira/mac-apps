import SwiftUI
import UniformTypeIdentifiers

enum Editor: Identifiable {
    case reference(Reference), folder(CollectionInfo), paste
    var id: String {
        switch self {
        case .reference(let r): return "r"+r.id
        case .folder(let f): return "f"+f.id
        case .paste: return "paste"
        }
    }
}

final class Store: ObservableObject {
    @Published private(set) var library = Library()
    @Published var filter = Filter.all
    @Published var panel: Panel?
    @Published var mapping = false
    @Published var search = ""
    @Published var previewID: String?
    @Published var showingActivity = false
    @Published var unavailable = Set<String>()
    private(set) var names = NameIndex([])
    @Published var editing: Editor?
    @Published var error: String?
    @Published var message = ""
    @Published var selecting = false
    @Published var selected = Set<String>()
    @Published var previous: Library?
    private var lastSave: Data?
    private var blocked = false
    private let url: URL
    private var timer: Timer?
    static let dragType = "com.spiiira.folio.reference"
    static let dropTypes = [UTType.fileURL.identifier, dragType]

    init(url: URL = URL.applicationSupportDirectory.appending(path:"Folio/Library.json")) {
        self.url = url
        if FileManager.default.fileExists(atPath:url.path) {
            do {
                library = try Library.read(url)
                names = NameIndex(library.references)
                lastSave = try Data(contentsOf:url)
            } catch {
                blocked = true
                self.error = "Couldn’t load the existing library. It won’t be overwritten. \(error.localizedDescription)"
            }
        }
    }

    func notify(_ text: String) {
        timer?.invalidate()
        message = text
        timer = Timer.scheduledTimer(withTimeInterval: 3.5, repeats:false) { [weak self] _ in self?.message = "" }
    }

    func navigate(_ choice: Filter = .all) {
        mapping = false
        previewID = nil
        filter = choice
        search = ""
        selecting = false
        selected.removeAll()
    }

    @discardableResult
    func replace(_ next: Library, _ toast: String = "", recordingTimes: Bool = false) -> Bool {
        do {
            guard !blocked else { throw Problem("The existing library could not be read. Saving is disabled to protect it.") }
            let data = try next.data()
            let fm = FileManager.default
            try fm.createDirectory(at:url.deletingLastPathComponent(), withIntermediateDirectories:true)
            if fm.fileExists(atPath:url.path) {
                guard try Data(contentsOf:url) == lastSave else { throw Problem("Your library changed elsewhere. Reopen Folio before editing.") }
            } else if lastSave != nil { throw Problem("The saved library moved. Reopen Folio before editing.") }
            try data.write(to:url, options:.atomic)
            lastSave = data
            if !recordingTimes { previous = library; names = NameIndex(next.references) }
            library = next
            if let previewID, !next.references.contains(where: { $0.id == previewID }) { self.previewID = nil }
            selected.formIntersection(Set(next.references.map(\.id)))
            if let id = filter.folder, next.folder(id) == nil { navigate() }
            if case .tag(let tag) = filter, !next.references.contains(where: { $0.tags.contains(tag) }) { navigate() }
            if !toast.isEmpty { notify(toast) }
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    func undo() {
        guard var previous else { return }
        let current = Dictionary(uniqueKeysWithValues: library.references.map { ($0.id, $0) })
        for i in previous.references.indices {
            let old = previous.references[i]
            if let live = current[old.id], live.path == old.path { previous.references[i].history = live.history }
        }
        if replace(previous,"Change undone") { self.previous = nil }
    }

    func change(_ r: Reference, apply: (inout Reference) -> Void) {
        var next = library
        guard let index = next.references.firstIndex(where: { $0.id == r.id }) else { return }
        apply(&next.references[index])
        replace(next)
    }

    func assign(_ ids: Set<String>, to folderID: String) {
        guard library.folder(folderID) != nil else { return }
        var next = library
        for i in next.references.indices where ids.contains(next.references[i].id) {
            if !next.references[i].folderIds.contains(folderID) { next.references[i].folderIds.append(folderID) }
        }
        if next == library { notify("Already in this collection"); return }
        if replace(next,"Added to collection") { selecting = false; selected.removeAll() }
    }

    func add(_ items: [Reference], to group: String?) {
        guard !items.isEmpty else { return }
        var next = library
        let target = group.flatMap { library.folder($0)?.id }
        let (new, linked) = next.add(items,to:target)
        var parts = [String]()
        if new > 0 { parts.append("\(new) added") }
        if linked > 0 { parts.append("\(linked) linked") }
        if new + linked < items.count { parts.append("\(items.count - new - linked) already included") }
        let toast = parts.joined(separator:" · ")
        if new + linked == 0 { notify(toast); return }
        if replace(next,toast) {
            if filter.folder != target || (target == nil && filter != .all) { navigate() }
            search = ""
        }
    }

    func receive(_ urls: [URL], to group: String?) {
        do { add(try urls.map(Reference.item),to:group) }
        catch { self.error = error.localizedDescription }
    }

    // Preserve Finder order even when the system supplies item providers asynchronously.
    func drop(_ providers: [NSItemProvider], to group: String?) -> Bool {
        if let item = providers.first(where: { $0.hasItemConformingToTypeIdentifier(Self.dragType) }) {
            guard let group else { return false }
            item.loadDataRepresentation(forTypeIdentifier:Self.dragType) { data,_ in
                guard let data, let id = String(data:data,encoding:.utf8) else { return }
                DispatchQueue.main.async { self.assign([id],to:group) }
            }
            return true
        }
        let files = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !files.isEmpty else { return false }
        let tasks = DispatchGroup()
        let result = DropResult(count:files.count)
        for (i, file) in files.enumerated() {
            tasks.enter()
            file.loadDataRepresentation(forTypeIdentifier:UTType.fileURL.identifier) { data,_ in
                let url = data.flatMap { URL(dataRepresentation:$0,relativeTo:nil) }
                DispatchQueue.main.async {
                    result.urls[i] = url
                    tasks.leave()
                }
            }
        }
        tasks.notify(queue:.main) {
            let urls = result.urls.compactMap { $0 }
            guard urls.count == files.count else {
                self.error = "Finder didn’t supply every path. Try Choose files instead."
                return
            }
            self.receive(urls,to:group)
        }
        return true
    }

    @MainActor
    func monitor() async {
        while !Task.isCancelled {
            guard await checkModifications() else { return }
            do { try await Task.sleep(for:.seconds(5)) } catch { return }
        }
    }

    @MainActor
    func checkModifications() async -> Bool {
        let files = library.references.filter { $0.path.validPath }
        let (stamps,broken) = await Task.detached(priority:.utility) {
            let dates = files.filter(\.markdown).compactMap { r in MarkdownFile.modified(r.path).map { (r.id, $0) } }
            let broken = files.filter { !$0.markdown && (try? $0.target()) == nil }.map(\.id)
            return (dates,broken)
        }.value
        if Task.isCancelled { return false }
        let dates = Dictionary(uniqueKeysWithValues: stamps)
        let paths = Dictionary(uniqueKeysWithValues:files.map { ($0.id,$0.path) })
        let missing = Set(files.filter(\.markdown).map(\.id)).subtracting(dates.keys).union(broken)
        if unavailable != missing { unavailable = missing }
        var next = library
        for i in next.references.indices {
            let r = next.references[i]
            guard paths[r.id] == r.path, let stamp = dates[r.id] else { continue }
            if var history = r.history {
                if history.latest != stamp {
                    history.changes.append(stamp)
                    next.references[i].history = history
                }
            } else {
                next.references[i].history = FileHistory(baseline:stamp)
            }
        }
        return next == library || replace(next,recordingTimes:true)
    }

    func copyActivity(_ rows: [ActivityEntry]) {
        guard !rows.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ActivityEntry.summary(rows),forType:.string)
        notify("Activity copied")
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = false
        panel.canCreateDirectories = false
        panel.prompt = "Add to Folio"
        panel.message = "Folders are added as a single reference. Files stay in place."
        if panel.runModal() == .OK { receive(panel.urls,to:filter.folder) }
    }

    func reveal(_ r: Reference) {
        do { NSWorkspace.shared.activateFileViewerSelecting([try r.target()]) }
        catch {
            let alert = NSAlert()
            alert.messageText = "Choose the original for “\(r.name)”"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle:"Choose original…")
            alert.addButton(withTitle:"Cancel")
            guard alert.runModal() == .alertFirstButtonReturn, let url = Self.locate(r) else { return }
            var next = library
            guard let i = next.references.firstIndex(where:{ $0.id == r.id }) else { return }
            next.references[i].history = nil
            next.references[i].path = url.path
            next.references[i].droppedName = nil
            if replace(next,"Location updated") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
    }

    static func locate(_ r: Reference) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !r.isFolder
        panel.canChooseDirectories = r.isFolder
        panel.resolvesAliases = false
        panel.message = "Choose the original for \(r.name). Only the reference will change."
        panel.prompt = "Link original"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        if url.lastPathComponent != r.filename {
            let alert = NSAlert()
            alert.messageText = "The names differ"
            alert.informativeText = "Link \(r.name) to \(url.path)?"
            alert.addButton(withTitle:"Link")
            alert.addButton(withTitle:"Cancel")
            if alert.runModal() != .alertFirstButtonReturn { return nil }
        }
        return url
    }

    func copy(_ rows: [Reference]) {
        guard !rows.isEmpty else { return }
        guard rows.allSatisfy({$0.path.validPath}) else {
            error = "One or more references need a full path. Choose the original in Finder first."
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if pasteboard.setString(rows.map(\.path).joined(separator:"\n"),forType:.string) {
            notify(rows.count == 1 ? "Path copied" : "\(rows.count) paths copied")
        } else { error = "Couldn’t copy. Select the path in the reference details." }
    }

    func backup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Folio Library.json"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let output = panel.url {
            do { try library.data().write(to:output,options:.atomic); notify("Backup saved") }
            catch { self.error = error.localizedDescription }
        }
    }

    func restore() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.prompt = "Review backup"
        guard panel.runModal() == .OK, let input = panel.url else { return }
        do {
            let next = try Library.read(input)
            let alert = NSAlert()
            alert.messageText = "Import \(next.references.count) references and \(next.folders.count) collections?"
            alert.informativeText = "This replaces your current library of \(library.references.count) references. Original files stay untouched. Export a backup first if you want to keep both."
            alert.addButton(withTitle:"Cancel")
            alert.addButton(withTitle:"Replace library")
            if alert.runModal() == .alertSecondButtonReturn && replace(next, "Library imported") { navigate() }
        } catch { self.error = "Choose a valid Folio JSON backup. \(error.localizedDescription)" }
    }
}

private final class DropResult {
    var urls: [URL?]
    init(count: Int) { urls = Array(repeating:nil,count:count) }
}
