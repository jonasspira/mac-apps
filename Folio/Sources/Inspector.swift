import SwiftUI

struct Inspector: View {
    @EnvironmentObject var store: Store
    let file: Reference
    @AppStorage("formatted") var formatted = false
    @State private var hierarchy = false
    @State private var showHistory = false
    @State private var relatedOpen = false
    private var peers: [Reference] { store.names.siblings[file.filename.lowercased()] ?? [] }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label("Inspector",systemImage:"sidebar.right").font(.caption.weight(.semibold)).foregroundStyle(Color.muted)
                Spacer()
                ActionIcon("xmark","Close inspector") { store.previewID = nil }
            }
            Text(file.name).font(.title3.weight(.semibold)).lineLimit(2)
            Text(file.subtitle).font(.system(.caption,design:.monospaced)).foregroundStyle(Color.muted)
                .textSelection(.enabled).lineLimit(3).truncationMode(.middle).help(file.subtitle)
            if !file.description.isEmpty { Text(file.description).font(.callout).lineLimit(3).textSelection(.enabled).help(file.description) }
            HStack {
                Button("Edit details…") { store.editing = .reference(file) }
                Button("Show in Finder") { store.reveal(file) }
            }
            if !file.folderIds.isEmpty || !file.tags.isEmpty {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach(file.folderIds.compactMap(store.library.folder)) { group in
                            Button(group.name) { store.navigate(.collection(group.id)) }
                                .buttonStyle(.plain).padding(5).background(Color.palette[group.color].opacity(0.28),in:Capsule())
                        }
                        ForEach(file.tags,id:\.self) { tag in Text(tag).foregroundStyle(Color.link) }
                    }.font(.caption)
                }.fixedSize(horizontal:false,vertical:true)
            }
            DisclosureGroup("Instruction hierarchy",isExpanded:$hierarchy) {
                ScrollView {
                    VStack(alignment:.leading) {
                        Text("Possible rules by folder and reported imports").font(.caption)
                        ForEach(file.instructions(in:store.library.references)) { rule in
                            Button(rule.subtitle) { store.previewID = rule.id }.buttonStyle(.link)
                        }
                        if file.notes.hasPrefix("Imports ") { Text(file.notes).textSelection(.enabled) }
                    }
                }.frame(maxHeight:90)
            }
            if peers.count > 1 {
                DisclosureGroup("\(peers.count) files named \(file.filename)",isExpanded:$relatedOpen) {
                    ScrollView {
                        VStack(alignment:.leading,spacing:6) {
                            ForEach(peers) { r in
                                Button {
                                    store.previewID = r.id
                                } label:{
                                    VStack(alignment:.leading,spacing:2) {
                                        Text(store.names.locations[r.id].flatMap { $0.isEmpty ? nil : $0 } ?? r.subtitle)
                                            .font(.callout.weight(.medium))
                                        if !r.description.isEmpty { Text(r.description).font(.caption).foregroundStyle(Color.muted) }
                                    }.frame(maxWidth:.infinity,alignment:.leading)
                                }.buttonStyle(.plain).disabled(r.id == file.id).help(r.path)
                            }
                        }.padding(5)
                    }.frame(maxHeight:110)
                }.font(.callout)
            }
            Picker("Inspector view",selection:$showHistory) {
                Text("Preview").tag(false); Text("Change log").tag(true)
            }.labelsHidden().pickerStyle(.segmented)
            if showHistory {
                LogView(files:[file],global:false)
            } else {
                if file.markdown {
                    HStack {
                        Toggle("Formatted",isOn:$formatted).toggleStyle(.checkbox)
                        Spacer()
                        Button("Compare…") { store.panel = .compare }
                    }
                    PreviewPane(file:file,formatted:formatted).id(store.unavailable.contains(file.id))
                } else { Text("Use Show in Finder to view this item.") }
            }
        }.padding(16).frame(minWidth:280,idealWidth:340,maxWidth:480,maxHeight:.infinity,alignment:.topLeading)
            .background(Color.rail)
    }
}

struct LogView: View {
    @EnvironmentObject var store: Store
    let files: [Reference]
    let global: Bool
    @State private var range = "All dates"
    @State private var customDay = Date()
    @State private var query = ""
    @State private var copied = false
    var entries: [ActivityEntry] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for:Date())
        let start = range == "Date" ? calendar.startOfDay(for:customDay) : range == "Today" ? today : range == "Last 7 days" ? calendar.date(byAdding:.day,value:-6,to:today)! : .distantPast
        return files.filter { r in
            query.isEmpty || ([r.path,r.name,r.description] + r.tags).contains { $0.localizedCaseInsensitiveContains(query) }
        }.flatMap { file in
            (file.history?.changes ?? []).enumerated().compactMap { index, date -> ActivityEntry? in
                date >= start && (range != "Date" || calendar.isDate(date,inSameDayAs:customDay)) ? ActivityEntry(file:file,date:date,index:index) : nil
            }
        }.sorted { $0.date > $1.date }
    }
    var body: some View {
        let rows = entries
        VStack(alignment:.leading,spacing:9) {
            if global { TextField("Filter by file, purpose or tag",text:$query).textFieldStyle(.roundedBorder) }
            HStack {
                Picker("Dates",selection:$range) {
                    ForEach(["Today","Last 7 days","Date","All dates"],id:\.self) { Text($0) }
                }.labelsHidden().fixedSize()
                Spacer()
                Button(copied ? "Copied" : "Copy for Jira") { store.copyActivity(rows); copied = true }.disabled(rows.isEmpty)
            }
            if range == "Date" { DatePicker("Activity on",selection:$customDay,displayedComponents:.date) }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:10) {
                    if rows.isEmpty {
                        Text("No recorded changes for this view.").foregroundStyle(Color.muted).padding(.vertical,8)
                    }
                    ForEach(rows) { entry in
                        VStack(alignment:.leading,spacing:3) {
                            Text(entry.timestamp).font(.callout.weight(.semibold))
                            if global {
                                Text(entry.file.description.isEmpty ? entry.file.name : entry.file.description)
                                Text(entry.file.subtitle).font(.caption).foregroundStyle(Color.muted).textSelection(.enabled)
                            }
                        }
                        Divider()
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            if !global, let baseline = files.first?.history?.baseline {
                Text("First known modification: \(baseline.formatted(date:.abbreviated,time:.standard))").font(.caption)
            }
            Text("Folio checks Markdown modification times every five seconds while the library is open. Only the latest change between checks can be recorded.")
                .font(.caption).foregroundStyle(Color.muted)
        }.task(id:copied) {
            guard copied else { return }
            do { try await Task.sleep(for:.seconds(2)); copied = false } catch {}
        }.onChange(of:range) { _,_ in copied = false }.onChange(of:query) { _,_ in copied = false }
    }
}

struct ActivitySheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Markdown activity").font(.title2.weight(.semibold))
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            LogView(files:store.library.references,global:true)
        }.padding(24).frame(width:610,height:490)
    }
}
