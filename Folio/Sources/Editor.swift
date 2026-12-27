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
            HStack {
                Label(group.name.trimmed.isEmpty ? "Collection" : group.name,systemImage:"folder.fill")
                    .foregroundStyle(group.tint).font(.headline).lineLimit(1)
                Spacer()
                Text(group.fixedRGB == nil ? "Follows theme" : "Fixed color").font(.caption)
            }.padding(12).background(group.tint.opacity(0.14),in:.rect(cornerRadius:8))
            Text("Theme colors").fontWeight(.medium)
            HStack(spacing:16) {
                ForEach(Color.palette.indices,id:\.self) { i in
                    swatch(Color.palette[i],"Theme color \(i+1)",group.fixedRGB == nil && group.color == i) {
                        group.color = i
                        group.fixedRGB = nil
                    }
                }
            }.padding(.leading,4)
            Divider()
            Text("Fixed colors").fontWeight(.medium)
            Text("These colors stay the same when you switch themes.").foregroundStyle(.secondary)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:10),spacing:16) {
                ForEach(Self.swatches.indices,id:\.self) { i in
                    let entry = Self.swatches[i]
                    swatch(Color(hex:entry.1),entry.0,group.fixedRGB == entry.1) {
                        group.fixedRGB = entry.1
                    }
                }
            }.padding(.vertical,4)
        }
    }

    static let swatches: [(String,Int)] = [
        ("Poppy",0xff4545), ("Flame",0xff6826), ("Tangerine",0xff9520), ("Honey",0xffc21a), ("Citron",0xd1db12),
        ("Kiwi",0x88d51c), ("Clover",0x32cf56), ("Jade",0x00c67c), ("Lagoon",0x00c5aa), ("Aqua",0x00ceda),
        ("Carmine",0xe82d58), ("Watermelon",0xff416a), ("Dragonfruit",0xf23492), ("Orchid",0xe744d4), ("Amethyst",0xb555ff),
        ("Iris",0x895bff), ("Indigo",0x626aff), ("Cobalt",0x387aff), ("Azure",0x039fff), ("Capri",0x00b8ec),
        ("Brick",0xcf5540), ("Copper",0xcd7337), ("Ochre",0xc49728), ("Olive",0x93a52d), ("Moss",0x52a748),
        ("Pine",0x189d79), ("Petrol",0x1696a6), ("Denim",0x5088bd), ("Slate",0x7788a2), ("Titanium",0x92979e)
    ]

    func swatch(_ color:Color,_ name:String,_ selected:Bool,action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Circle().fill(color).frame(width:27,height:27)
                .overlay { if selected { Image(systemName:"checkmark").font(.caption.bold()).foregroundStyle(.white).padding(3).background(.black.opacity(0.68),in:Circle()) } }
                .overlay(Circle().stroke(Color.ink,lineWidth:selected ? 2 : 0).padding(-3))
        }.buttonStyle(.plain).help(name).accessibilityLabel(name)
            .accessibilityAddTraits(selected ? .isSelected : [])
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
            TextField("Tags, AI tools or Jira keys, separated by commas",text:$tags)
            TextField("Notes",text:$item.notes,axis:.vertical).lineLimit(2...4)
            Text("Collections").fontWeight(.medium)
            ScrollView {
                LazyVGrid(columns:[GridItem(.flexible(),alignment:.leading),GridItem(.flexible(),alignment:.leading)],spacing:9) {
                    ForEach(store.library.folders) { f in
                        Toggle(isOn:Binding(get:{item.folderIds.contains(f.id)},set:{ on in
                            item.folderIds.removeAll { $0 == f.id }
                            if on { item.folderIds.append(f.id) }
                        })) { Label(f.name,systemImage:"folder.fill").foregroundStyle(f.tint).lineLimit(1) }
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
