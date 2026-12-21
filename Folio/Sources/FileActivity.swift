import Foundation
import Darwin

extension Reference {
    var markdown: Bool {
        !isFolder && ["md","markdown","mdown","mkd","mdx"].contains((filename as NSString).pathExtension.lowercased())
    }
}

struct FileHistory: Equatable, Codable {
    let baseline: Date
    var changes: [Date] = []
    var latest: Date { changes.last ?? baseline }
}

struct NameIndex {
    private(set) var siblings = [String: [Reference]]()
    private(set) var locations = [String: String]()

    init(_ references: [Reference]) {
        siblings = Dictionary(grouping: references.filter { !$0.isFolder }, by: { $0.filename.lowercased() })
        for group in siblings.values where group.count > 1 {
            let paths = group.map { ($0, ($0.path.macPath.parent as NSString).pathComponents) }
            // Count each suffix once per file. Home and project instructions often share several folder names.
            var counts = [String:Int]()
            for (_, parts) in paths {
                for n in parts.indices { counts[parts.suffix(n + 1).joined(separator:"/"), default:0] += 1 }
            }
            for (file, parts) in paths {
                let name = parts.indices.map { parts.suffix($0 + 1).joined(separator:"/") }
                    .first { counts[$0] == 1 }
                locations[file.id] = (name ?? file.path.parent).replacingOccurrences(of:"//",with:"/")
            }
        }
    }
}

enum MarkdownFile {
    static let previewLimit = 96 * 1024

    static func modified(_ path: String) -> Date? {
        let url = URL(fileURLWithPath:path.macPath)
        guard let info = try? url.resolvingSymlinksInPath().resourceValues(forKeys:[.contentModificationDateKey,.isRegularFileKey]),
              info.isRegularFile == true else { return nil }
        return info.contentModificationDate
    }

    static func preview(_ file: Reference) throws -> String {
        guard file.markdown, file.path.validPath else { throw Problem("Choose a Markdown file with a full path to preview it.") }
        let fd = open(file.path.macPath, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw Problem("This file is unavailable. Check its location or access in Finder.") }
        let handle = FileHandle(fileDescriptor:fd,closeOnDealloc:true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd,&info) == 0, info.st_mode & S_IFMT == S_IFREG else { throw Problem("Preview is available for regular Markdown files.") }
        let bytes = try handle.read(upToCount:previewLimit + 1) ?? Data()
        let clipped = bytes.count > previewLimit
        var data = Data(bytes.prefix(previewLimit))
        let encoding: String.Encoding = data.starts(with:[0xff,0xfe]) || data.starts(with:[0xfe,0xff]) ? .utf16 : .utf8
        var text = String(data:data,encoding:encoding)
        if clipped && text == nil {
            for _ in 0..<3 where text == nil { data.removeLast(); text = String(data:data,encoding:encoding) }
        }
        guard let text, !text.contains("\0") else { throw Problem("Folio couldn’t display this file as UTF-8 or UTF-16 text.") }
        if text.isEmpty { return "This file is empty." }
        return text + (clipped ? "\n\n[Preview limited to the first 96 KB.]" : "")
    }
}

struct ActivityEntry: Identifiable {
    let file: Reference
    let date: Date
    let index: Int
    var id: String { "\(file.id)-\(index)" }
    var timestamp: String { date.formatted(date:.abbreviated,time:.standard) }
    var copyLine: String {
        let label = file.description.trimmed.isEmpty ? file.name : file.description
        return "\(timestamp) — \(label) — \(file.path)"
    }
}
