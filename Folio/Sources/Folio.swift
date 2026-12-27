import SwiftUI

@main
struct FolioApp: App {
    @StateObject private var store = Store()
    @AppStorage("appearance") var appearance = "Default"
    var body: some Scene {
        Window("Folio",id:"library") {
            Workspace().id(appearance)
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .frame(minWidth:990,minHeight:620)
                .onOpenURL { url in if url.isFileURL { store.receive([url],to:nil) } }
        }
        .defaultSize(width:1230,height:790)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing:.newItem) {
                Button("Choose files and folders…") { store.choose() }.keyboardShortcut("o")
                Button("New collection…") { store.editing = .folder(CollectionInfo(name:"",color:store.library.folders.count % 6)) }.keyboardShortcut("n")
                Button("Paste paths…") { store.editing = .paste }.keyboardShortcut("v",modifiers:[.command,.shift])
                Divider()
                Button("Import Folio library…") { store.restore() }
                Button("Export backup…") { store.backup() }.keyboardShortcut("e",modifiers:[.command,.shift])
            }
            CommandGroup(after:.undoRedo) {
                Button("Undo last library change") { store.undo() }.disabled(store.previous == nil || store.editing != nil)
            }
        }
    }
}

struct Workspace: View {
    @EnvironmentObject var store: Store

    @AppStorage("board") var board = true
    @AppStorage("mode") var mode = Grouping.collection
    @AppStorage("sort") var sort = "My order"
    @FocusState var searching: Bool
    var lib: Library { store.library }
    var rows: [Reference] {
        let a = lib.filtered(store.filter,query:store.search).filter { store.filter != .missing || store.unavailable.contains($0.id) }
        if sort == "Name" { return a.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
        if sort == "Path" { return a.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending } }
        return a
    }

    var body: some View {
        HStack(spacing:0) {
            SideRail(board:$board)
            Divider()
            VStack(spacing:0) {
                header
                Divider()
                HSplitView {
                    content(rows).frame(minWidth:405,maxWidth:.infinity)
                    if let id = store.previewID, let r = lib.references.first(where:{ $0.id == id }) {
                        Inspector(file:r)
                    }
                }
            }.background(Color.base)
        }.ignoresSafeArea(.container,edges:.top)
            .foregroundStyle(Color.ink)
            .overlay(alignment:.bottom) {
                if !store.message.isEmpty && !store.selecting {
                    HStack(spacing:14) {
                        Text(store.message)
                        if store.previous != nil {
                            Button("Undo") { store.undo() }.buttonStyle(.plain).underline()
                        }
                    }.padding(.vertical,10).padding(.horizontal,16).foregroundStyle(Color.base)
                        .background(Color.bold,in:.rect(cornerRadius:9)).shadow(radius:4).padding(.bottom,22)
                }
            }
            .background {
                Button("") { searching = true }.keyboardShortcut("f").hidden()
                Button("") { store.panel = .commands }.keyboardShortcut("k").hidden()
            }
            .task(id:lib.references.map { [$0.id,$0.path,$0.kind] }) { await store.monitor() }
            .sheet(item:$store.panel) { panel in
                ToolsPanel(panel:panel).environmentObject(store).preferredColorScheme(.dark)
            }
            .sheet(isPresented:$store.showingActivity) { ActivitySheet().environmentObject(store) }
            .sheet(item:$store.editing) { editor in
                EditorView(editor:editor).environmentObject(store).preferredColorScheme(.dark)
            }
            .alert("Folio",isPresented:Binding(get:{ store.error != nil && store.editing == nil },
                                                set:{ if !$0 { store.error = nil } })) {
                Button("OK") { store.error = nil }
            } message: { Text(store.error ?? "") }
    }

    var header: some View {
        HStack(spacing:10) {
            HStack(spacing:9) {
                Image(systemName:"magnifyingglass").foregroundStyle(Color.muted)
                TextField("Search names, paths, tags…",text:$store.search)
                    .textFieldStyle(.plain).focused($searching)
                    .onExitCommand { store.search = ""; searching = false }
                if store.search.isEmpty {
                    Text("⌘ F").font(.caption).foregroundStyle(Color.muted)
                } else {
                    Button { store.search = "" } label:{ Image(systemName:"xmark.circle.fill") }.buttonStyle(.plain)
                }
            }.frame(maxWidth:430,minHeight:33).padding(.horizontal,10)
                .overlay(RoundedRectangle(cornerRadius:6).stroke(searching ? Color.link : Color.muted.opacity(0.5),lineWidth:searching ? 2 : 1))
            Spacer(minLength:10)
            Button("Paste paths") { store.editing = .paste }.buttonStyle(FolioButton())
            Button { store.choose() } label:{ Label("Choose files",systemImage:"plus") }
                .buttonStyle(FolioButton(primary:true)).help("Choose files and folders    ⌘O")
        }.padding(.horizontal,28).padding(.top,28).padding(.bottom,15)
    }

    func content(_ items: [Reference]) -> some View {
        VStack(spacing:0) {
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    Text(store.filter.title(in:lib)).font(.system(size:27,weight:.semibold)).lineLimit(1)
                    Text("\(items.count) \(items.count == 1 ? "reference" : "references")")
                        .font(.system(size:13)).foregroundStyle(Color.muted)
                }
                Spacer()
                Picker("View",selection:Binding(get:{ store.mapping ? 2 : board ? 0 : 1 },set:{ value in
                    store.mapping = value == 2
                    board = value == 0
                    store.selecting = false
                    store.selected.removeAll()
                })) {
                    Label("Board",systemImage:"rectangle.grid.2x2").tag(0)
                    Label("List",systemImage:"list.bullet").tag(1)
                    Label("Map",systemImage:"point.3.connected.trianglepath.dotted").tag(2)
                }.labelsHidden().pickerStyle(.segmented).frame(width:203)
            }.padding(.top,22).padding(.bottom,19)
            if store.mapping {
                ConnectionMap(items:items)
            } else {
            HStack(spacing:10) {
                if board {
                    Picker("Group by",selection:$mode) { ForEach(Grouping.allCases,id:\.self) { Text($0.rawValue).tag($0) } }.fixedSize()
                } else {
                    Picker("Sort by",selection:$sort) { ForEach(["My order","Name","Path"],id:\.self) { Text($0) } }.fixedSize()
                }
                if let id = store.filter.folder, let f = lib.folder(id) {
                    Button("Edit collection") { store.editing = .folder(f) }.buttonStyle(.link)
                }
                Spacer()
                if !items.isEmpty {
                    Button(store.selecting ? "Done" : "Select") {
                        store.selected.removeAll(); store.selecting.toggle()
                    }.buttonStyle(FolioButton())
                }
                Button {
                    store.editing = .folder(CollectionInfo(name:"",color:lib.folders.count % 6))
                } label:{ Label("New collection",systemImage:"plus") }.buttonStyle(FolioButton())
            }.padding(.bottom,16)
            ScrollView {
                LazyVStack(spacing:18) {
                    if lib.references.isEmpty && store.filter == .all && store.search.isEmpty {
                        welcome
                    } else if items.isEmpty {
                        VStack(spacing:9) {
                            Image(systemName:store.search.isEmpty ? "tray" : "magnifyingglass").font(.title)
                            Text(store.search.isEmpty ? "No references here yet" : "No matches").font(.headline)
                            Button("Show all references") { store.navigate() }.buttonStyle(.link)
                        }.frame(maxWidth:.infinity).padding(40)
                    }
                    if board {
                        let sections = lib.sections(items,by:mode,includeEmpty:store.filter == .all && store.search.isEmpty)
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:338),spacing:17,alignment:.top)],spacing:17) {
                            ForEach(sections) { group in GroupCard(group:group,board:$board) }
                        }
                    } else if !items.isEmpty {
                        LazyVStack(spacing:0) {
                            ForEach(items) { r in
                                if items.first?.id != r.id { Divider() }
                                ReferenceRow(r:r,color:(store.filter.folder ?? r.folderIds.first).flatMap(lib.folder)?.tint ?? Color.muted,list:true)
                            }
                        }.clipShape(.rect(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).stroke(Color.line))
                    }
                }.padding(2).padding(.bottom,60)
            }
            if store.selecting { selectionBar(items) }
            }
        }.padding(.horizontal,28).modifier(TargetArea(group:store.filter.folder))
    }

    var welcome: some View {
        HStack(spacing:18) {
            Image(systemName:"square.and.arrow.down.on.square").font(.system(size:29,weight:.light)).foregroundStyle(Color.link)
            VStack(alignment:.leading,spacing:6) {
                Text("Drop files or folders from Finder").font(.system(size:17,weight:.semibold))
                Text("Drop onto a collection or anywhere on the board. Folio remembers full paths and leaves the originals in place.")
                    .foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                Button("Import a Folio backup…") { store.restore() }.buttonStyle(.link).padding(.top,3)
            }
            Spacer()
        }.padding(22).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color.raised,in:.rect(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.line,style:StrokeStyle(lineWidth:1.5,dash:[6,4])))
    }

    func selectionBar(_ items:[Reference]) -> some View {
        HStack(spacing:15) {
            Text("\(store.selected.count) selected").fontWeight(.medium)
            Button("Select visible") { store.selected.formUnion(items.map(\.id)) }
            Spacer()
            Menu("Add to collection") {
                ForEach(lib.folders) { f in Button(f.name) { store.assign(store.selected,to:f.id) } }
            }.fixedSize().disabled(store.selected.isEmpty || lib.folders.isEmpty)
            Button("Copy paths") { store.copy(lib.references.filter { store.selected.contains($0.id) }) }
                .disabled(store.selected.isEmpty)
        }.padding(.vertical,14)
    }
}
