import SwiftUI
import UniformTypeIdentifiers

struct PacksView: View {
    @EnvironmentObject private var store: PackStore
    @State private var showEditor = false
    @State private var editing: NamedPack?
    @State private var importer = false
    @State private var exportJSON = false
    @State private var exportCSV = false
    @State private var jsonDoc = BenchFile(data: Data(), name: "m18-logs.json")
    @State private var csvDoc = BenchFile(data: Data(), name: "m18-logs.csv")
    @State private var errorText: String?

    var body: some View {
        List {
            Section {
                Text("Name a pack, keep its history on this device, and import or export JSON/CSV logs from the desktop bench.")
                    .font(.footnote)
                    .foregroundStyle(BenchTheme.muted)
                    .listRowBackground(BenchTheme.bg)
            }
            ForEach(store.packs) { pack in
                Button {
                    store.select(pack.id)
                    editing = pack
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(pack.name).foregroundStyle(BenchTheme.text).font(.headline)
                            Spacer()
                            if let verdict = pack.latest?.verdict {
                                Text(verdict.label)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(BenchTheme.verdictColor(verdict))
                            }
                        }
                        Text("\(pack.chemistry.label) · \(pack.cellCount)S · \(pack.readings.count) reads")
                            .font(.caption)
                            .foregroundStyle(BenchTheme.muted)
                    }
                }
                .listRowBackground(BenchTheme.surface)
                .swipeActions {
                    Button(role: .destructive) { store.delete(id: pack.id) } label: { Text("Delete") }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(BenchTheme.bg.ignoresSafeArea())
        .navigationTitle("Packs")
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button("Import") { importer = true }
                Menu("Export") {
                    Button("JSON") { prepareJSON() }
                    Button("CSV") { prepareCSV() }
                }
                Button("Add") {
                    editing = nil
                    showEditor = true
                }
            }
        }
        .sheet(isPresented: $showEditor) {
            PackEditorView(existing: nil)
                .environmentObject(store)
        }
        .sheet(item: $editing) { pack in
            PackEditorView(existing: pack)
                .environmentObject(store)
        }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.json, .commaSeparatedText, .plainText, .data]) { result in
            switch result {
            case .success(let url):
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    try store.importData(data)
                } catch {
                    errorText = error.localizedDescription
                }
            case .failure(let error):
                errorText = error.localizedDescription
            }
        }
        .fileExporter(isPresented: $exportJSON, document: jsonDoc, contentType: .json, defaultFilename: jsonDoc.name) { _ in }
        .fileExporter(isPresented: $exportCSV, document: csvDoc, contentType: .commaSeparatedText, defaultFilename: csvDoc.name) { _ in }
        .alert("Import failed", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
        .safeAreaInset(edge: .bottom) {
            if store.packs.isEmpty {
                Button("Restore sample packs") { store.seedSamples() }
                    .padding()
            }
        }
    }

    private func prepareJSON() {
        do {
            jsonDoc = BenchFile(data: try store.exportJSON(), name: "m18-logs.json")
            exportJSON = true
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func prepareCSV() {
        csvDoc = BenchFile(data: Data(store.exportCSV().utf8), name: "m18-logs.csv")
        exportCSV = true
    }
}

struct BenchFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, .plainText] }
    var data: Data
    var name: String

    init(data: Data, name: String) {
        self.data = data
        self.name = name
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        name = "import"
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
