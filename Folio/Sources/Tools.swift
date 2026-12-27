import SwiftUI

struct Theme {
    let name:String
    let colors:[Color]
    init(_ name:String,_ values:[Int]) {
        self.name = name
        colors = values.map(Color.init(hex:))
    }
    static let all = [
        Theme("Default",[0x1f1f21,0x18191a,0x242528,0x1c2b42,0x85b8ff,0x357de8,0xbf63f3,0xfca700,0x82b536,0xe774bb,0x42b2d7]),
        Theme("Midnight",[0x091428,0x050c1b,0x11223c,0x173b65,0x37ceff,0x268aff,0x965aff,0xffad00,0x00dca2,0xff3987,0x00d6ff]),
        Theme("Ember",[0x1c1210,0x110b09,0x2e1b15,0x592910,0xff9833,0xff6314,0xed2450,0xffbb00,0x9db51e,0xe545aa,0x18a0c4]),
        Theme("Forest",[0x0c1916,0x06100e,0x142b22,0x164839,0x00df9b,0x00bd80,0x00c8c6,0xffac00,0x96cf00,0xed4678,0x298aff]),
        Theme("Graphite",[0x151515,0x090909,0x252525,0x23354f,0x52a2ff,0x237aff,0x949598,0xd3d5d8,0x667e9c,0x9366fa,0x00abd4])
    ]
    static var current:Theme {
        let name = UserDefaults.standard.string(forKey:"appearance")
        return all.first { $0.name == name } ?? all[0]
    }
}

extension Store {
    func copyPrompt() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Discovery.prompt,forType:.string)
        notify("Discovery prompt copied")
    }
}

struct ToolsPanel: View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    @AppStorage("appearance") var appearance = "Default"
    @AppStorage("rules") var rules = ""
    let panel:Panel
    @State private var input = ""
    @State private var field = "Filename"
    @State private var other = ""
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text(panel == .discovery ? "AI Discovery" : panel.rawValue.capitalized + (panel == .smart ? " collections" : ""))
                    .font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            switch panel {
            case .themes:
                ForEach(Theme.all,id:\.name) { theme in
                    Button {
                        store.panel = nil
                        appearance = theme.name
                    } label:{
                        HStack {
                            Text(theme.name).bold()
                            if appearance == theme.name { Image(systemName:"checkmark") }
                            Spacer()
                            ForEach(5..<11,id:\.self) { i in Circle().fill(theme.colors[i]).frame(width:22,height:22) }
                        }.padding().background(theme.colors[0],in:.rect(cornerRadius:9))
                    }.buttonStyle(.plain)
                }
            case .discovery: DiscoveryReview()
            case .compare:
                if let left = store.library.references.first(where:{ $0.id == store.previewID }) {
                    Picker("Compare with",selection:$other) {
                        Text("Choose a file").tag("")
                        ForEach(store.library.references.filter { $0.markdown && $0.id != left.id }) { r in Text(r.subtitle).tag(r.id) }
                    }
                    HStack(alignment:.top) {
                        comparison(left)
                        if let right = store.library.references.first(where:{ $0.id == other }) { comparison(right) }
                    }
                }
            case .smart: smart
            case .commands: commands
            }
            Spacer(minLength:0)
        }.padding(24).frame(width:panel == .compare ? 910 : 660,height:510).background(Color.base)
    }

    func comparison(_ file:Reference) -> some View {
        VStack(alignment:.leading) {
            Text(file.subtitle).font(.caption).lineLimit(2)
            PreviewPane(file:file,formatted:false)
        }
    }

    var saved:[String] { rules.components(separatedBy:"\n").filter { !$0.isEmpty } }
    var smart:some View {
        VStack {
            HStack {
                Picker("Match",selection:$field) {
                    ForEach(["Filename","Path","Tag","AI tool","Days"],id:\.self) { Text($0) }
                }.fixedSize()
                TextField(field == "Days" ? "Modified within this many days" : "Contains…",text:$input)
                Button("Save") {
                    let rule = field + " · " + input.trimmed
                    rules = (saved.filter { $0 != rule } + [rule]).joined(separator:"\n")
                    store.navigate(.smart(rule))
                    dismiss()
                }.disabled(input.trimmed.isEmpty || (field == "Days" && (Int(input) ?? 0) < 1))
            }
            List(saved,id:\.self) { rule in
                HStack {
                    Button(rule) { store.navigate(.smart(rule)); dismiss() }
                    Spacer()
                    Button("Remove") {
                        rules = saved.filter { $0 != rule }.joined(separator:"\n")
                        if store.filter == .smart(rule) { store.navigate() }
                    }
                }
            }
        }
    }

    func matches(_ name:String) -> Bool { input.isEmpty || name.localizedCaseInsensitiveContains(input) }
    var commands:some View {
        VStack {
            TextField("Find a file, collection or command",text:$input).textFieldStyle(.roundedBorder)
            List {
                ForEach([Panel.themes,.discovery,.smart],id:\.self) { tool in
                    let label = tool == .discovery ? "AI Discovery" : tool == .smart ? "Smart collections" : "Themes"
                    if matches(label) { Button(label) { store.panel = tool } }
                }
                if matches("Markdown activity") { Button("Markdown activity") { dismiss(); store.showingActivity = true } }
                if matches("Copy discovery prompt") { Button("Copy discovery prompt") { store.copyPrompt(); dismiss() } }
                ForEach(store.library.folders.filter { matches($0.name) }) { folder in
                    Button("Collection · " + folder.name) { store.navigate(.collection(folder.id)); dismiss() }
                }
                ForEach(store.library.filtered(.all,query:input)) { r in
                    Button(r.name + "   " + r.subtitle) { store.navigate(); store.previewID = r.id; dismiss() }
                }
            }.buttonStyle(.plain)
        }
    }
}

struct DiscoveryReview: View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    @State private var input = ""
    @State private var rows = [Discovery]()
    @State private var selected = Set<String>()
    @State private var folder = ""
    @State private var status = ""
    @State private var parsing = false
    var body:some View {
        let known = Set(store.library.references.map { ($0.path.macPath as NSString).standardizingPath })
        VStack(alignment:.leading,spacing:12) {
            Text("Copy the prompt into an assistant with project access. Paste its reply here to review the paths and suggested labels.")
            HStack {
                Button("Copy discovery prompt") { store.copyPrompt(); status = "Copied" }
                Button("Paste results") { input = NSPasteboard.general.string(forType:.string) ?? "" }
                Button("Review") {
                    selected = []
                    let raw = input
                    parsing = true
                    Task {
                        rows = await Task.detached { Discovery.parse(raw) }.value
                        status = "\(rows.count) Markdown paths recognized"
                        parsing = false
                    }
                }.disabled(input.trimmed.isEmpty)
                Text(parsing ? "Checking…" : status).font(.caption)
            }
            TextEditor(text:$input).font(.body.monospaced()).frame(height:75)
                .onChange(of:input) { _,_ in rows = []; selected = []; status = "" }
            List(rows) { item in
                let tracked = known.contains(item.id)
                HStack {
                    Toggle("",isOn:Binding(get:{selected.contains(item.id)},set:{ enabled in
                        if enabled { selected.insert(item.id) } else { selected.remove(item.id) }
                    })).labelsHidden().disabled(tracked || !item.available)
                    VStack(alignment:.leading) {
                        Text(item.id).font(.callout.bold()).textSelection(.enabled)
                        Text([item.file.description,item.file.tags.joined(separator:", "),item.suggestion,item.file.notes].filter { !$0.isEmpty }.joined(separator:" · ")).font(.caption)
                    }
                    Spacer()
                    Text(tracked ? "Tracked" : item.available ? "New" : "Unavailable").foregroundStyle(item.available ? Color.link : .orange)
                }
            }
            if let error = store.error { Text(error).foregroundStyle(.orange) }
            HStack {
                Picker("Add to",selection:$folder) {
                    Text("Unsorted").tag("")
                    ForEach(store.library.folders) { f in Text(f.name).tag(f.id) }
                }
                Button("Add selected (\(selected.count))") {
                    let files = rows.filter { selected.contains($0.id) && !known.contains($0.id) }.map(\.file)
                    guard files.allSatisfy({ MarkdownFile.modified($0.path) != nil }) else {
                        status = "A file moved. Review again."
                        selected = []
                        return
                    }
                    store.add(files,to:folder.isEmpty ? nil : folder)
                    if store.error == nil { dismiss() }
                }.disabled(selected.isEmpty)
            }
        }.disabled(parsing)
    }
}

struct PreviewPane: View {
    let file:Reference
    let formatted:Bool
    @State private var text = ""
    var body:some View {
        ScrollView {
            Group {
                if formatted {
                    LazyVStack(alignment:.leading,spacing:5) {
                        let lines = text.components(separatedBy:"\n")
                        ForEach(lines.indices,id:\.self) { i in
                            let line = lines[i]
                            let depth = line.prefix(while: { $0 == "#" }).count
                            let heading = depth > 0 && line.dropFirst(depth).first == " "
                            let content = heading ? String(line.dropFirst(depth+1)) : line.hasPrefix("- ") ? "• " + line.dropFirst(2) : line
                            Text((try? AttributedString(markdown:String(content),options:.init(interpretedSyntax:.inlineOnlyPreservingWhitespace))) ?? AttributedString(String(content)))
                                .font(heading ? (depth == 1 ? .title2.bold() : .headline) : .body)
                        }
                    }
                } else { Text(verbatim:text).font(.body.monospaced()) }
            }.textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(12)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Color.raised,in:.rect(cornerRadius:7))
        .task(id:file) {
            text = "Loading…"
            let result = await Task.detached { () -> String in
                do { return try MarkdownFile.preview(file) } catch { return error.localizedDescription }
            }.value
            if !Task.isCancelled { text = result }
        }
    }
}

struct ConnectionMap:View {
    @EnvironmentObject var store:Store
    let items:[Reference]
    @State private var showRules = false
    @State private var focus = ""
    @State private var zoom = 1.0
    var body:some View {
        let files = items.filter { focus.isEmpty || $0.folderIds.contains(focus) }
        VStack {
            HStack {
                Picker("Focus",selection:$focus) {
                    Text("All collections").tag("")
                    ForEach(store.library.folders) { f in Text(f.name).tag(f.id) }
                }.labelsHidden()
                Toggle("Rules",isOn:$showRules).toggleStyle(.checkbox)
                Image(systemName:"magnifyingglass")
                Slider(value:$zoom,in:0.75...1.6).frame(width:95)
            }
            ScrollView([.vertical,.horizontal]) {
                LazyVStack(alignment:.leading,spacing:16) {
                    if files.isEmpty { Text("No connections in this view.") }
                    ForEach(files) { file in
                        let related = showRules ? file.instructions(in:store.library.references) : []
                        let groups = showRules ? related.map { rule in CollectionInfo(id:rule.id,name:(store.names.locations[rule.id].map { $0 + " · " } ?? "") + rule.name,color:1) } : file.folderIds.compactMap(store.library.folder)
                        HStack(spacing:0) {
                            Button {
                                store.previewID = file.id
                            } label:{
                                VStack(alignment:.leading) {
                                    Text(file.name).bold()
                                    Text(store.names.locations[file.id] ?? file.path.parent).lineLimit(2).truncationMode(.middle)
                                }.padding(10*zoom).frame(width:180*zoom,alignment:.leading)
                                    .background(store.previewID == file.id ? Color.selected : Color.raised,in:.rect(cornerRadius:9))
                                    .overlay(RoundedRectangle(cornerRadius:9).stroke(store.previewID == file.id ? Color.link : Color.line))
                            }.help(file.path)
                            if groups.isEmpty { Text(showRules ? "   No linked rules" : "   Unsorted").foregroundStyle(Color.muted) }
                            Canvas { context,size in
                                for (index,f) in groups.enumerated() {
                                    var path = Path()
                                    let end = (CGFloat(index)+0.5)*size.height/CGFloat(groups.count)
                                    path.move(to:CGPoint(x:0,y:size.height/2))
                                    path.addCurve(to:CGPoint(x:size.width,y:end),control1:CGPoint(x:size.width/2,y:size.height/2),control2:CGPoint(x:size.width/2,y:end))
                                    context.stroke(path,with:.color(Color.palette[f.color]),lineWidth:store.previewID == file.id ? 3 : 1.5)
                                }
                            }.frame(width:48*zoom,height:CGFloat(groups.count)*40*zoom)
                            VStack(spacing:0) {
                                ForEach(groups) { f in
                                    Button {
                                        if showRules { store.previewID = f.id }
                                        else { focus = focus == f.id ? "" : f.id }
                                    } label:{
                                        Text(f.name).lineLimit(1).padding(7).frame(width:145*zoom)
                                            .background(Color.palette[f.color].opacity(focus == f.id ? 0.55 : 0.22),in:.rect(cornerRadius:7))
                                    }.frame(height:40*zoom).help(f.name)
                                }
                            }
                        }.buttonStyle(.plain).font(.system(size:13*zoom))
                    }
                }.padding(4)
            }
        }
    }
}
