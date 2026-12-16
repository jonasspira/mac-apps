import AppKit
import UniformTypeIdentifiers

@main
struct FolioTests {
    static func main() throws {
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
        precondition(old.version == 4 && old.references[0].path == "/Example/Draft.md")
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
        print("[██████████] Folio tests passed")
    }
}
