import SwiftUI

struct EditorView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let editor: Editor
    @State private var item: Reference
    @State private var group: CollectionInfo
    @State private var tags: String
    @State private var pasted = ""
    @State private var asFolders = false
    @State private var removing = false
    @State private var warning = ""

    init(editor: Editor) {
        self.editor = editor
        var r = Reference(path:"",name:"",kind:"file")
        var f = CollectionInfo(name:"",color:0)
        if case .reference(let original) = editor { r = original }
        if case .folder(let original) = editor { f = original }
        _item = State(initialValue:r)
        _group = State(initialValue:f)
        _tags = State(initialValue:r.tags.joined(separator:", "))
    }

    var existing: Bool { store.library.folder(group.id) != nil }
    var isItem: Bool { if case .reference = editor { return true }; return false }
    var title: String {
        switch editor {
        case .reference: return "Reference details"
        case .folder: return existing ? "Edit collection" : "New collection"
        case .paste: return "Paste paths"
        }
    }

    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text(title).font(.title2.weight(.semibold))
            switch editor {
            case .folder: folderForm
            case .paste: pasteForm
            case .reference: referenceForm
            }
            if !warning.isEmpty || store.error != nil {
                Text(store.error ?? warning).foregroundStyle(.red).fixedSize(horizontal:false,vertical:true)
            }
            Divider()
            HStack {
                if existing || isItem {
                    Button("Remove…",role:.destructive) { removing = true }
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(title == "Paste paths" ? "Add references" : "Save",action:save)
                    .keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:535)
            .alert(isItem ? "Remove this reference?" : "Remove this collection?",isPresented:$removing) {
                Button("Cancel",role:.cancel) {}
                Button("Remove",role:.destructive) {
                    var next = store.library
                    if isItem { next.references.removeAll { $0.id == item.id } }
                    else { next.removeFolder(group.id) }
                    if store.replace(next,"Removed from library") { dismiss() }
                }
            } message:{ Text(isItem ? "The original stays on your Mac." : "All references stay in your library.") }
            .onDisappear { store.error = nil }
    }

    var folderForm: some View {
        VStack(alignment:.leading,spacing:14) {
            TextField("Collection name",text:$group.name).textFieldStyle(.roundedBorder)
            HStack(spacing:12) {
                Text("Color").fontWeight(.medium)
                ForEach(0..<Color.palette.count,id:\.self) { i in
                    Button { group.color = i } label:{
                        Circle().fill(Color.palette[i]).frame(width:24,height:24)
                            .overlay(Circle().stroke(Color.ink,lineWidth:group.color == i ? 2 : 0).padding(-3))
                    }.buttonStyle(.plain).accessibilityLabel(["Blue","Purple","Saffron","Lime","Pink","Teal","Gray"][i])
                }
            }
            Text("Collections group references without creating or moving folders in Finder.").foregroundStyle(.secondary)
        }
    }
    var pasteForm: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("One full path per line. You can also drag items directly from Finder onto the board.")
                .foregroundStyle(.secondary)
            TextEditor(text:$pasted).font(.system(.body,design:.monospaced)).frame(height:145)
                .overlay(RoundedRectangle(cornerRadius:5).stroke(Color.line))
            Toggle("Treat all as folders",isOn:$asFolders)
            if let id = store.filter.folder, let group = store.library.folder(id) {
                Text("Add to \(group.name)").foregroundStyle(.secondary)
            }
        }
    }
    var referenceForm: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                TextField("Display name",text:$item.name)
                Toggle("Favorite",isOn:$item.favorite)
            }
            Text("Full path").fontWeight(.medium)
            Text(item.subtitle).textSelection(.enabled).font(.system(.body,design:.monospaced))
                .lineLimit(3).truncationMode(.middle).help(item.subtitle)
                .frame(maxWidth:.infinity,alignment:.leading).padding(10).background(Color.rail,in:.rect(cornerRadius:6))
            HStack {
                Button("Show in Finder") {
                    do { NSWorkspace.shared.activateFileViewerSelecting([try item.target()]); warning = "" }
                    catch { warning = error.localizedDescription }
                }.disabled(!item.path.validPath)
                Button("Copy path") { store.copy([item]); warning = "" }.disabled(!item.path.validPath)
                Button("Choose original…") {
                    if let url = Store.locate(item) {
                        item.path = url.path
                        item.droppedName = nil
                        warning = ""
                    }
                }
            }
            DisclosureGroup("Edit path manually") {
                TextField("Full path",text:$item.path).font(.system(.body,design:.monospaced))
                Toggle("Folder",isOn:Binding(get:{item.isFolder},set:{item.kind = $0 ? "directory" : "file"}))
            }
            TextField("Purpose or Jira issue",text:$item.description,axis:.vertical).lineLimit(1...3)
            TextField("Tags, separated by commas",text:$tags)
            TextField("Notes",text:$item.notes,axis:.vertical).lineLimit(2...4)
            Text("Collections").fontWeight(.medium)
            ScrollView {
                LazyVGrid(columns:[GridItem(.flexible(),alignment:.leading),GridItem(.flexible(),alignment:.leading)],spacing:9) {
                    ForEach(store.library.folders) { f in
                        Toggle(isOn:Binding(get:{item.folderIds.contains(f.id)},set:{ on in
                            item.folderIds.removeAll { $0 == f.id }
                            if on { item.folderIds.append(f.id) }
                        })) { Label(f.name,systemImage:"folder.fill").foregroundStyle(Color.palette[f.color]).lineLimit(1) }
                    }
                }.padding(2)
            }.frame(height:85)
        }.textFieldStyle(.roundedBorder)
    }

    func save() {
        store.error = nil
        var next = store.library
        switch editor {
        case .reference(let original):
            guard let i = next.references.firstIndex(where:{ $0.id == item.id }) else { return }
            if item.path != original.path {
                guard item.path.validPath else { warning = "Enter a full Mac path."; return }
                item.droppedName = nil
            }
            item.name = item.name.trimmed
            var seen = Set<String>()
            item.tags = tags.components(separatedBy:",").map(\.trimmed).filter { !$0.isEmpty && seen.insert($0).inserted }
            item.history = original.path == item.path && original.kind == item.kind ? next.references[i].history : nil
            next.references[i] = item
        case .folder:
            group.name = group.name.trimmed
            if let i = next.folders.firstIndex(where:{ $0.id == group.id }) { next.folders[i] = group }
            else { next.folders.append(group) }
        case .paste:
            let paths = pasted.components(separatedBy:.newlines).filter { !$0.trimmed.isEmpty }
            guard !paths.isEmpty && paths.allSatisfy(\.validPath) else { warning = "Use one path per line starting with / or ~/."; return }
            let items = paths.map { path in
                var isDirectory: ObjCBool = false
                _ = FileManager.default.fileExists(atPath:path.macPath,isDirectory:&isDirectory)
                return Reference(path:path,name:Reference.title(for:path),kind:(asFolders || path.hasSuffix("/") || isDirectory.boolValue) ? "directory":"file")
            }
            store.add(items,to:store.filter.folder)
            if store.error == nil { dismiss() }
            return
        }
        if store.replace(next,"Saved on this Mac") { dismiss() }
    }
}
