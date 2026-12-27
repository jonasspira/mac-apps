import AppKit
import UniformTypeIdentifiers

@main
struct FolioTests {
    @MainActor
    static func main() async throws {
        try existingLibraryChecks()
        try await previewAndHistory()
        print("[██████████] Folio tests passed")
    }

    @MainActor
    static func previewAndHistory() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path:"Folio-v2-\(UUID().uuidString)")
        let left = root.appending(path:"Atlas/docs/AGENTS.md")
        let right = root.appending(path:"Beacon/docs/AGENTS.md")
        for file in [left,right] {
            try fm.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
            try Data("# Project instructions\n".utf8).write(to:file)
        }
        let location = root.appending(path:"Library.json")
        let store = Store(url:location)
        store.receive([left,right,root],to:nil)
        let first = store.library.references[0]
        let second = store.library.references[1]
        precondition(store.names.locations[first.id] == "Atlas/docs")
        precondition(store.names.locations[second.id] == "Beacon/docs")
        precondition(store.names.siblings["agents.md"]?.count == 2)

        let reply = "\(left.path) | Project notes | Project | Claude, Codex | Rules | \(right.path) | Atlas"
        let found = Discovery.parse([reply,reply,"Unknown.md | Notes | Folder | Claude | Docs | | "].joined(separator:"\n"))
        precondition(found.count == 2 && found[0].available && !found[1].available)
        let imported = found[0].file
        precondition(imported.matchesRule("AI tool · Codex"))
        precondition(imported.matchesRule("Filename · agents"))
        precondition(imported.instructions(in:[second]) == [second])
        precondition(!Filter.shared.matches(imported))
        let initial = MarkdownFile.modified(left.path)!
        let preview = try MarkdownFile.preview(first)
        precondition(preview == "# Project instructions\n" && MarkdownFile.modified(left.path) == initial)
        precondition((try? MarkdownFile.preview(store.library.references[2])) == nil)
        let firstCheck = await store.checkModifications()
        precondition(firstCheck && store.library.references[0].history == FileHistory(baseline:initial))
        precondition(store.library.references[2].history == nil)
        store.change(first) { $0.description = "DEMO-123 · Build instructions" }
        try Data("## Revised\n".utf8).write(to:left,options:.atomic)
        try fm.setAttributes([.modificationDate:initial.addingTimeInterval(60)],ofItemAtPath:left.path)
        let changedDate = MarkdownFile.modified(left.path)!
        let changed = await store.checkModifications()
        let unchanged = await store.checkModifications()
        precondition(changed && unchanged)
        let recorded = store.library.references[0]
        precondition(recorded.history == FileHistory(baseline:initial,changes:[changedDate]))
        precondition(store.library.references[1].history?.changes == [])
        let jira = ActivityEntry(file:recorded,date:changedDate,index:0)
        precondition(jira.copyLine.contains("DEMO-123") && jira.copyLine.hasSuffix(left.path))
        precondition(ActivityEntry.summary([jira]).contains("DEMO-123"))
        precondition(recorded.matchesRule("Days · 7"))
        store.undo()
        precondition(store.library.references[0].description.isEmpty && store.library.references[0].history == recorded.history)
        let reopened = Store(url:location)
        let reopenedCheck = await reopened.checkModifications()
        precondition(reopenedCheck && reopened.library == store.library)
        let serialized = try String(contentsOf:location,encoding:.utf8)
        precondition(!serialized.contains("## Revised"))
        try fm.moveItem(at:left,to:root.appending(path:"Relocated.md"))
        let missingCheck = await reopened.checkModifications()
        precondition(missingCheck && reopened.unavailable.contains(first.id))
        precondition(reopened.library.references[0].history == recorded.history)
        precondition((try? MarkdownFile.preview(first)) == nil)

        let bytes = Data(repeating:65,count:MarkdownFile.previewLimit-1) + Data("𐐀".utf8)
        try bytes.write(to:right)
        let clipped = try MarkdownFile.preview(second)
        precondition(clipped.hasSuffix("[Preview limited to the first 96 KB.]"))
        precondition((try? Data(contentsOf:right)) == bytes)
        try "Café".write(to:right,atomically:true,encoding:.utf16)
        let utf16 = try MarkdownFile.preview(second)
        precondition(utf16 == "Café")
        print("[█████████░] Checked duplicate paths, read-only previews and persisted change history")
    }

    static func existingLibraryChecks() throws {
        let fm = FileManager.default
        let directory = fm.temporaryDirectory.appending(path:"Folio-\(UUID().uuidString)")
        let original = directory.appending(path:"Project & Notes")
        let other = directory.appending(path:"Other")
        try fm.createDirectory(at:original,withIntermediateDirectories:true)
        try fm.createDirectory(at:other,withIntermediateDirectories:true)
        let file = original.appending(path:"STATUS.md")
        let second = other.appending(path:"STATUS.md")
        let content = Data("A source that must not change".utf8)
        try content.write(to:file)
        try content.write(to:second)
        let third = original.appending(path:"Café #100% & résumé.md")
        try content.write(to:third)
        let location = directory.appending(path:"Library.json")
        let s = Store(url:location)
        let f = s.library.folders[0].id
        let g = s.library.folders[1].id
        print("[██░░░░░░░░] Checking Finder file URL drops")
        let providers = [file,other,third].map { NSItemProvider(object:$0 as NSURL) }
        precondition(s.drop(providers,to:f))
        let limit = Date().addingTimeInterval(6)
        while s.library.references.isEmpty && Date() < limit {
            RunLoop.main.run(until: Date().addingTimeInterval(0.04))
        }
        precondition(s.error == nil, s.error ?? "")
        let rows = s.library.references
        precondition(rows.map(\.path) == [file.path,other.path,third.path])
        precondition(rows[0].name == "Project & Notes · STATUS.md")
        precondition(rows[1].isFolder && !rows[0].isFolder)
        let target = try rows[0].target()
        precondition(target.path == file.path)
        s.receive([file,second,file],to:g)
        precondition(s.library.references.count == 4 && s.library.references[0].folderIds == [f,g])
        precondition(s.library.references.last?.name == "Other · STATUS.md")

        print("[████░░░░░░] Checking multiple collections, filtering and groups")
        s.change(s.library.references[0]) {
            $0.favorite = true; $0.tags = ["Today","Writing"]; $0.notes = "Testing search"
        }
        let lib = s.library
        precondition(lib.filtered(.shared,query:"").count == 1)
        precondition(lib.filtered(.favorites,query:"Testing skills").count == 1)
        precondition(lib.filtered(.tag("Today"),query:"").count == 1)
        precondition(lib.sections(lib.references,by:.filename,includeEmpty:false).first(where:{$0.title == "STATUS.md"})?.rows.count == 2)
        precondition(lib.sections(lib.references,by:.collection,includeEmpty:false).count == 2)
        precondition(lib.sections(lib.references,by:.tag,includeEmpty:false).count == 3)
        precondition(Store(url:location).library == lib)

        print("[██████░░░░] Checking existing browser backup formats")
        let browser = """
        {"schema":"markdown-reference-library","version":4,"folders":[{"id":"a","name":"Plans","color":0}],"references":[{"id":"b","name":"Draft","droppedName":"Draft.md","kind":"file","path":"","description":"","notes":"","tags":[],"favorite":false,"folderIds":["a"]}]}
        """
        let backup = directory.appending(path:"backup.json")
        try Data(browser.utf8).write(to:backup)
        let restored = try Library.read(backup)
        precondition(restored.references[0].filename == "Draft.md" && !restored.references[0].path.validPath)
        let v3 = browser.replacingOccurrences(of:"\"version\":4",with:"\"version\":3")
            .replacingOccurrences(of:"\"droppedName\":\"Draft.md\",\"kind\":\"file\",\"path\":\"\"",
                                  with:"\"kind\":\"file\",\"path\":\"/Example/Draft.md\"")
        try Data(v3.utf8).write(to:backup)
        let old = try Library.read(backup)
        precondition(old.version == 5 && old.references[0].path == "/Example/Draft.md")
        var tinted = lib
        precondition(tinted.folders[0].fixedRGB == nil)
        tinted.folders[0].fixedRGB = 0xff4545
        try tinted.data().write(to:backup)
        let restoredColors = try Library.read(backup)
        precondition(restoredColors == tinted && restoredColors.folders[1].fixedRGB == nil)
        tinted.folders[0].fixedRGB = nil
        precondition(tinted == lib)
        var duplicate = lib
        duplicate.references[1].path = file.path
        precondition((try? duplicate.data()) == nil)

        print("[████████░░] Checking source safety and save protection")
        var changed = lib
        changed.removeFolder(f)
        precondition(changed.references.count == 4 && changed.references[0].folderIds == [g])
        precondition(s.replace(changed))
        s.undo()
        precondition(s.library == lib)
        precondition((try? Data(contentsOf:file)) == content)
        precondition((try? Data(contentsOf:second)) == content)
        precondition((try? Data(contentsOf:third)) == content)
        try Data("invalid".utf8).write(to:location)
        precondition(!s.replace(changed))
        let damaged = Store(url:location)
        precondition(!damaged.replace(changed))
        precondition((try? String(contentsOf:location,encoding:.utf8)) == "invalid")
    }
}
