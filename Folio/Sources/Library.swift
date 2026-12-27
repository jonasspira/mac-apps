import Foundation

struct Problem: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var leaf: String { (self as NSString).lastPathComponent }
    var parent: String { (self as NSString).deletingLastPathComponent }
    var macPath: String { (self as NSString).expandingTildeInPath }
    var validPath: Bool {
        (hasPrefix("/") || hasPrefix("~/")) && !contains("\0") && !contains("\n") && !contains("\r")
    }
}

struct CollectionInfo: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name: String
    var color: Int
    var fixedRGB: Int?
}

struct Reference: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var path: String
    var name: String
    var kind: String
    var description = ""
    var notes = ""
    var tags: [String] = []
    var favorite = false
    var folderIds: [String] = []
    var history: FileHistory?
    var droppedName: String?
    var isFolder: Bool { kind == "directory" }
    var filename: String { path.isEmpty ? (droppedName ?? name) : path.leaf }
    var subtitle: String { path.isEmpty ? "\(filename) · Choose original" : path }
    static func title(for path: String) -> String {
        let common = ["agents.md","readme.md","status.md","skill.md","memory.md","claude.md","instructions.md"]
        let prefix = common.contains(path.leaf.lowercased()) && path.parent != "/" ? path.parent.leaf + " · " : ""
        return prefix + path.leaf
    }
    static func item(_ url: URL) throws -> Self {
        guard url.isFileURL, url.path.validPath else { throw Problem("Choose a local file or folder with a single-line path.") }
        // Ask only about the dropped item. Previewing the selected document is a separate action.
        let folder = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? url.hasDirectoryPath
        return Self(path: url.path, name: title(for: url.path), kind: folder ? "directory" : "file")
    }
    func target() throws -> URL {
        guard path.validPath else { throw Problem("Choose the original item to give this reference a full Mac path.") }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path.macPath, isDirectory: &isDirectory),
              isDirectory.boolValue == isFolder else {
            throw Problem("Folio can’t find the original here. Choose it again to update this reference.")
        }
        return URL(fileURLWithPath: path.macPath, isDirectory: isFolder)
    }
}

struct Library: Codable, Equatable {
    var schema = "markdown-reference-library"
    var version = 5
    var folders = ["Working docs", "Skills", "Projects", "Reference"].enumerated().map {
        CollectionInfo(name: $0.element, color: $0.offset)
    }
    var references: [Reference] = []

    func folder(_ id: String) -> CollectionInfo? { folders.first { $0.id == id } }

    mutating func add(_ items: [Reference], to destination: String?) -> (added: Int, linked: Int) {
        var index = [String: Int]()
        for (i, item) in references.enumerated() where item.path.validPath { index[item.path.macPath] = i }
        var added = 0, linked = 0
        for var item in items {
            if let i = index[item.path.macPath] {
                if let id = destination, !references[i].folderIds.contains(id) {
                    references[i].folderIds.append(id)
                    linked += 1
                }
            } else {
                if let id = destination { item.folderIds = [id] }
                index[item.path.macPath] = references.count
                references.append(item)
                added += 1
            }
        }
        return (added, linked)
    }

    mutating func removeFolder(_ id: String) {
        folders.removeAll { $0.id == id }
        for i in references.indices { references[i].folderIds.removeAll { $0 == id } }
    }

    func validate() throws {
        guard schema == "markdown-reference-library", version == 5,
              folders.count <= 500, references.count <= 10000 else {
            throw Problem("Use a Folio library with up to 500 collections and 10,000 references.")
        }
        let groupIDs = Set(folders.map(\.id))
        var ids = Set<String>(), names = Set<String>(), paths = Set<String>()
        for f in folders {
            guard !f.id.isEmpty, ids.insert(f.id).inserted, !f.name.trimmed.isEmpty, f.name.count <= 2000,
                  names.insert(f.name.trimmed.lowercased()).inserted, (0...6).contains(f.color),
                  (0...0xffffff).contains(f.fixedRGB ?? 0) else {
                throw Problem("Each collection needs a unique name and a valid color.")
            }
        }
        for r in references {
            guard !r.id.isEmpty, ids.insert(r.id).inserted, !r.name.trimmed.isEmpty, r.name.count <= 300,
                  r.kind == "file" || r.kind == "directory", r.folderIds.allSatisfy(groupIDs.contains),
                  Set(r.folderIds).count == r.folderIds.count, r.tags.count <= 100,
                  r.tags.allSatisfy({ !$0.trimmed.isEmpty && $0.count <= 150 && !$0.contains(",") }),
                  Set(r.tags).count == r.tags.count, r.notes.count <= 100000, r.description.count <= 10000 else {
                throw Problem("Check reference names, tags, and collections. An entry is invalid or too long.")
            }
            if r.path.isEmpty {
                guard let name = r.droppedName, !name.trimmed.isEmpty, !name.contains("/") else {
                    throw Problem("Choose an original item or enter a path.")
                }
            } else {
                guard !r.path.trimmed.isEmpty, r.path.count <= 20000, !r.path.contains("\0"),
                      !r.path.contains("\n"), !r.path.contains("\r"), paths.insert(r.path).inserted else {
                    throw Problem("Each path must be unique and fit on a single line.")
                }
            }
        }
    }

    func data() throws -> Data {
        try validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let result = try encoder.encode(self)
        guard result.count <= 20000000 else { throw Problem("This library exceeds 20 MB.") }
        return result
    }

    static func read(_ url: URL) throws -> Library {
        guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 20000000 else {
            throw Problem("This backup is larger than 20 MB.")
        }
        let data = try Data(contentsOf: url)
        var library = try JSONDecoder().decode(Self.self, from: data)
        if [3,4].contains(library.version) { library.version = 5 }
        try library.validate()
        return library
    }
}

enum Panel: String, Identifiable {
    case discovery, commands, compare, smart, themes
    var id: String { rawValue }
}

enum Filter: Equatable {
    case shared, recent, missing, smart(String)
    case all, favorites, unsorted, collection(String), tag(String)
    var folder: String? { if case .collection(let id) = self { return id }; return nil }
    func title(in library: Library) -> String {
        switch self {
        case .shared: return "Shared files"
        case .recent: return "Last 7 days"
        case .missing: return "Missing files"
        case .smart(let rule): return rule
        case .all: return "All references"
        case .favorites: return "Favorites"
        case .unsorted: return "Unsorted"
        case .collection(let id): return library.folder(id)?.name ?? "All references"
        case .tag(let tag): return "#\(tag)"
        }
    }
    func matches(_ r: Reference) -> Bool {
        switch self {
        case .shared: return r.folderIds.count > 1
        case .missing: return true
        case .recent: return Calendar.current.date(byAdding:.day,value:-7,to:Date())! <= (r.history?.latest ?? .distantPast)
        case .smart(let rule): return r.matchesRule(rule)
        case .all: return true
        case .favorites: return r.favorite
        case .unsorted: return r.folderIds.isEmpty
        case .collection(let id): return r.folderIds.contains(id)
        case .tag(let tag): return r.tags.contains(tag)
        }
    }
}

enum Grouping: String, CaseIterable {
    case collection = "Collection", tag = "Tag", filename = "Filename", location = "Location"
}

struct SectionData: Identifiable {
    let id: String
    let title: String
    let color: Int
    var collection: String?
    var rows: [Reference] = []
}

extension Library {
    func filtered(_ filter: Filter, query: String) -> [Reference] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return references.filter { r in
            guard filter.matches(r) else { return false }
            if terms.isEmpty { return true }
            let groups = r.folderIds.compactMap { folder($0)?.name }
            let words = [r.name,r.subtitle,r.description,r.notes] + r.tags + groups
            return terms.allSatisfy { term in words.contains { $0.localizedCaseInsensitiveContains(term) } }
        }
    }

    func sections(_ rows: [Reference], by mode: Grouping, includeEmpty: Bool) -> [SectionData] {
        var output = [SectionData]()
        if mode == .collection {
            let unsorted = rows.filter { $0.folderIds.isEmpty }
            if !unsorted.isEmpty {
                output.append(SectionData(id:"inbox", title:"Unsorted", color:6, rows:unsorted))
            }
            var mapping = [String:[Reference]]()
            for r in rows { for id in r.folderIds { mapping[id, default: []].append(r) } }
            for f in folders {
                let entries = mapping[f.id] ?? []
                if includeEmpty || !entries.isEmpty {
                    output.append(SectionData(id:"folder:"+f.id, title:f.name, color:f.color, collection:f.id, rows:entries))
                }
            }
        } else {
            var mapping = [String:[Reference]]()
            for r in rows {
                let keys: [String]
                switch mode {
                case .tag: keys = r.tags.isEmpty ? [""] : r.tags
                case .filename: keys = [r.filename]
                default: keys = [r.path.parent]
                }
                for key in keys { mapping[key, default: []].append(r) }
            }
            for key in mapping.keys.sorted(by:{ $0.localizedStandardCompare($1) == .orderedAscending }) {
                let missing = mode == .tag ? "Untagged" : "Location not set"
                output.append(SectionData(id:mode.rawValue+":"+key, title:key.isEmpty ? missing : key,
                                          color:output.count % 6, rows:mapping[key] ?? []))
            }
        }
        return output
    }
}
