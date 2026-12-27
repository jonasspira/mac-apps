import SwiftUI
import UniformTypeIdentifiers

extension Color {
    init(hex: Int) {
        self.init(.sRGB,red:Double(hex >> 16 & 255)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
    }
    static var theme: Theme { Theme.current }
    static var base: Color { theme.colors[0] }
    static var rail: Color { theme.colors[1] }
    static var raised: Color { theme.colors[2] }
    static let ink = Color(hex:0xe2e3e4)
    static let muted = Color(hex:0xa9abaf)
    static let line = Color(hex:0x393a3f)
    static var selected: Color { theme.colors[3] }
    static var link: Color { theme.colors[4] }
    static let bold = Color.white
    static var palette: [Color] { Array(theme.colors.dropFirst(5)) + [.muted] }
}

extension CollectionInfo {
    var tint: Color { fixedRGB.map(Color.init(hex:)) ?? Color.palette[color] }
}

struct FolioButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.medium))
            .padding(.horizontal,12).frame(height:32)
            .foregroundStyle(primary ? Color.base : .ink)
            .background(primary ? Color.bold : Color.raised,in:.rect(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).stroke(primary ? .clear : Color.line))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct ActionIcon: View {
    let symbol: String
    let title: String
    var color: Color = .muted
    let action: () -> Void
    @State private var hover = false
    init(_ symbol: String,_ title: String, color: Color = .muted, action: @escaping () -> Void) {
        self.symbol = symbol; self.title = title; self.color = color; self.action = action
    }
    var body: some View {
        Button(action:action) {
            Image(systemName:symbol).font(.system(size:14,weight:.medium)).foregroundStyle(color)
                .frame(width:27,height:28).contentShape(Rectangle())
                .background(hover ? Color.primary.opacity(0.09) : .clear,in:.rect(cornerRadius:5))
        }.buttonStyle(.plain).onHover { hover = $0 }.help(title).accessibilityLabel(title)
    }
}

struct TargetArea: ViewModifier {
    @EnvironmentObject var store: Store
    let group: String?
    @State private var active = false
    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .onDrop(of:group == nil ? [UTType.fileURL.identifier] : Store.dropTypes,isTargeted:$active) {
                store.drop($0,to:group)
            }
            .overlay {
                if active {
                    RoundedRectangle(cornerRadius:9).strokeBorder(
                        AngularGradient(stops:[
                            .init(color:Color.palette[0],location:0),.init(color:Color.palette[0],location:0.25),
                            .init(color:Color.palette[1],location:0.25),.init(color:Color.palette[1],location:0.5),
                            .init(color:Color.palette[2],location:0.5),.init(color:Color.palette[2],location:0.75),
                            .init(color:Color.palette[3],location:0.75),.init(color:Color.palette[3],location:1)
                        ],center:.center,angle:.degrees(225)),lineWidth:3).allowsHitTesting(false)
                }
            }
    }
}

struct SideRail: View {
    @EnvironmentObject var store: Store
    @Binding var board: Bool
    @AppStorage("rules") var rules = ""
    private var lib: Library { store.library }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:9) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:43,height:43)
                VStack(alignment:.leading,spacing:0) {
                    Text("Folio").font(.system(size:22,weight:.semibold))
                    Text("Markdown library").font(.system(size:12)).foregroundStyle(Color.muted)
                }
                Spacer()
            }.padding(.horizontal,15).padding(.top,38).padding(.bottom,21)
            ScrollView {
                VStack(alignment:.leading,spacing:3) {
                    nav(.all,"square.grid.2x2")
                    nav(.favorites,"star")
                    nav(.unsorted,"tray")
                    nav(.shared,"link")
                    nav(.recent,"calendar")
                    nav(.missing,"exclamationmark.triangle")
                    lower("line.3.horizontal.decrease.circle","Smart collections…") { store.panel = .smart }
                    ForEach(rules.components(separatedBy:"\n").filter { !$0.isEmpty },id:\.self) { rule in
                        nav(.smart(rule),"sparkle.magnifyingglass")
                    }
                    HStack {
                        Text("Collections").font(.system(size:12,weight:.semibold)).foregroundStyle(Color.muted)
                        Spacer()
                        ActionIcon("plus","New collection") { newFolder() }
                    }.padding(.top,15).padding(.leading,10)
                    ForEach(lib.folders) { f in
                        nav(.collection(f.id),"folder.fill",f.tint)
                            .modifier(TargetArea(group:f.id))
                            .contextMenu {
                                Button("Edit collection…") { store.editing = .folder(f) }
                                Button("Move up") { shift(f,-1) }.disabled(lib.folders.first == f)
                                Button("Move down") { shift(f,1) }.disabled(lib.folders.last == f)
                                Button("Copy paths") { store.copy(lib.references.filter { $0.folderIds.contains(f.id) }) }
                            }
                    }
                    if !tags.isEmpty {
                        Text("Tags").font(.system(size:12,weight:.semibold)).foregroundStyle(Color.muted)
                            .padding(.top,22).padding(.bottom,6).padding(.leading,10)
                        ForEach(tags,id:\.self) { nav(.tag($0),"tag") }
                    }
                }.padding(.horizontal,12)
            }
            Divider()
            VStack(alignment:.leading,spacing:2) {
                lower("clock.arrow.circlepath","Markdown activity") { store.showingActivity = true }
                lower("doc.on.clipboard","Copy discovery prompt") { store.copyPrompt() }
                lower("sparkles","AI Discovery…") { store.panel = .discovery }
                lower("paintpalette","Theme · " + Theme.current.name) { store.panel = .themes }
                lower("command","Commands    ⌘K") { store.panel = .commands }
                lower("square.and.arrow.down","Import library…") { store.restore() }
                lower("square.and.arrow.up","Export backup…") { store.backup() }
                Label("Stored on this Mac",systemImage:"lock").font(.caption)
                    .foregroundStyle(Color.muted).padding(.leading,8).padding(.top,8)
            }.padding(14)
        }.frame(width:211).background(Color.rail)
    }

    var tags: [String] { Set(lib.references.flatMap(\.tags)).sorted() }
    func nav(_ filter: Filter,_ icon: String,_ color: Color? = nil) -> some View {
        let active = filter == store.filter
        return Button {
            store.navigate(filter)
            if filter.folder != nil { board = false }
            if case .tag = filter { board = false }
        } label:{
            HStack(spacing:10) {
                Image(systemName:icon).frame(width:18).foregroundStyle(color ?? (active ? Color.link : .muted))
                Text(filter.title(in:lib)).fontWeight(active ? .semibold : .regular).lineLimit(1)
                Spacer(minLength:0)
                Text("\(filter == .missing ? store.unavailable.count : lib.references.filter(filter.matches).count)").font(.caption).monospacedDigit()
            }.padding(.horizontal,10).frame(height:34)
                .foregroundStyle(active ? Color.link : .ink)
                .background(active ? Color.selected : .clear,in:.rect(cornerRadius:6)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    func lower(_ image: String,_ title: String,_ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Label(title,systemImage:image).frame(maxWidth:.infinity,alignment:.leading)
                .padding(.horizontal,8).frame(height:30).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(Color.ink)
    }
    func newFolder() { store.editing = .folder(CollectionInfo(name:"",color:lib.folders.count % 6)) }
    func shift(_ collection: CollectionInfo,_ offset: Int) {
        var next = lib
        guard let i = next.folders.firstIndex(of:collection), next.folders.indices.contains(i+offset) else { return }
        next.folders.swapAt(i,i+offset); store.replace(next)
    }
}

struct ReferenceRow: View {
    @EnvironmentObject var store: Store
    let r: Reference
    let color: Color
    let list: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing:3) {
            Button {
                if store.selecting {
                    if store.selected.contains(r.id) { store.selected.remove(r.id) } else { store.selected.insert(r.id) }
                } else { store.previewID = r.id }
            } label:{
                HStack(spacing:10) {
                    if store.selecting { Image(systemName:store.selected.contains(r.id) ? "checkmark.square.fill" : "square") }
                    Image(systemName:r.isFolder ? "folder.fill" : "doc.text")
                        .font(.system(size:list ? 17 : 20)).frame(width:23).foregroundStyle(color)
                    if list && store.previewID == nil {
                        Text(r.name).fontWeight(.medium).lineLimit(1).frame(width:175,alignment:.leading)
                        context
                    } else {
                        VStack(alignment:.leading,spacing:5) {
                            Text(r.name).font(.system(size:13,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                            context
                        }
                    }
                    Spacer(minLength:0)
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain).help(r.subtitle)
            if r.folderIds.count > 1 {
                Button {
                    store.previewID = r.id
                    store.mapping = true
                } label:{
                    HStack(spacing:-3) {
                        ForEach(r.folderIds.prefix(3),id:\.self) { id in
                            Circle().fill(store.library.folder(id)?.tint ?? Color.muted).frame(width:10,height:10)
                        }
                        Text(String(r.folderIds.count)).font(.caption).padding(.leading,6)
                    }
                }.buttonStyle(.plain).help(r.folderIds.compactMap { store.library.folder($0)?.name }.joined(separator:", "))
            }
            if store.unavailable.contains(r.id) { Image(systemName:"exclamationmark.triangle").foregroundStyle(.orange) }
            ActionIcon(r.favorite ? "star.fill" : "star",r.favorite ? "Remove favorite" : "Favorite",
                       color:r.favorite ? Color.palette[2] : .muted) { store.change(r) { $0.favorite.toggle() } }
            ActionIcon("magnifyingglass.circle",r.path.validPath ? "Show in Finder" : "Choose original in Finder") { store.reveal(r) }
            ActionIcon(r.path.validPath ? "doc.on.doc" : "link",r.path.validPath ? "Copy path" : "Link original") {
                if r.path.validPath { store.copy([r]) } else { store.reveal(r) }
            }
        }.padding(.horizontal,10).frame(height:list ? 47 : 64)
            .background((store.selected.contains(r.id) || store.previewID == r.id) ? Color.selected : hovering ? Color.primary.opacity(0.06) : Color.raised)
            .onHover { hovering = $0 }
            .onDrag {
                let provider = NSItemProvider()
                provider.registerDataRepresentation(forTypeIdentifier:Store.dragType,visibility:.ownProcess) { complete in
                    complete(Data(r.id.utf8),nil)
                    return nil
                }
                return provider
            }
            .contextMenu {
                Button("Show in Finder") { store.reveal(r) }
                Button("Copy path") { store.copy([r]) }.disabled(!r.path.validPath)
                Button("Compare…") { store.previewID = r.id; store.panel = .compare }.disabled(!r.markdown)
                Button("Edit reference…") { store.editing = .reference(r) }
                Divider()
                Menu("Add to collection") {
                    ForEach(store.library.folders) { f in
                        Button(f.name) { store.assign([r.id],to:f.id) }.disabled(r.folderIds.contains(f.id))
                    }
                }
                Button("Move up") { shift(-1) }
                Button("Move down") { shift(1) }
            }
    }

    @ViewBuilder var context: some View {
        if let location = store.names.locations[r.id], !location.isEmpty {
            Text(r.description.isEmpty ? location : location + " · " + r.description)
                .font(.caption).foregroundStyle(Color.muted).lineLimit(1).truncationMode(.middle)
        } else { path }
    }
    var path: some View {
        Text(r.subtitle).font(.system(size:11.5,design:.monospaced))
            .foregroundStyle(Color.muted).lineLimit(1).truncationMode(.head)
    }
    func shift(_ offset: Int) {
        var next = store.library
        guard let i = next.references.firstIndex(of:r), next.references.indices.contains(i+offset) else { return }
        next.references.swapAt(i,i+offset); store.replace(next)
    }
}

struct GroupCard: View {
    @EnvironmentObject var store: Store
    let group: SectionData
    var tint: Color { group.collection.flatMap(store.library.folder)?.tint ?? Color.palette[group.color] }
    @Binding var board: Bool
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Image(systemName: "folder.fill").foregroundStyle(tint).font(.system(size:16))
                Button(group.title) {
                    if let id = group.collection { store.navigate(.collection(id)); board = false }
                }.buttonStyle(.plain).font(.system(size:14,weight:.semibold)).lineLimit(1)
                    .truncationMode(.head).help(group.title).allowsHitTesting(group.collection != nil)
                Text("\(group.rows.count)").font(.caption).padding(.horizontal,6).padding(.vertical,2)
                    .background(Color.primary.opacity(0.08),in:.rect(cornerRadius:4))
                Spacer(minLength:2)
                if !group.rows.isEmpty {
                    ActionIcon("doc.on.doc","Copy paths in \(group.title)") { store.copy(group.rows) }
                }
                if let id = group.collection, let folder = store.library.folder(id) {
                    ActionIcon("ellipsis","Edit collection") { store.editing = .folder(folder) }
                }
            }.frame(height:45).padding(.horizontal,8)
            if group.rows.isEmpty {
                Text("Drop files or folders here").font(.system(size:13)).foregroundStyle(Color.muted)
                    .frame(maxWidth:.infinity,minHeight:74)
                    .overlay(RoundedRectangle(cornerRadius:7).stroke(Color.muted.opacity(0.5),style:StrokeStyle(lineWidth:1,dash:[4,4])))
            } else {
                LazyVStack(spacing:0) {
                    ForEach(group.rows) { r in
                        if group.rows.first?.id != r.id { Divider() }
                        ReferenceRow(r:r,color:tint,list:false)
                    }
                }.clipShape(.rect(cornerRadius:7)).overlay(RoundedRectangle(cornerRadius:7).stroke(Color.line))
            }
        }.padding(.horizontal,8).padding(.bottom,8)
            .background(tint.opacity(0.14),in:.rect(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).stroke(tint.opacity(0.48)))
            .modifier(TargetArea(group:group.collection ?? store.filter.folder))
    }
}
