import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Back up now, the copies kept, Restore, and the CSV export. A restore replaces everything, so it says what the file
/// holds and asks first.
struct BackupView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var copies: [Copy] = []
    @State private var isWorking = false
    @State private var isPicking = false
    @State private var offered: Backup?
    @State private var failure: String?
    @State private var toast: FancyToast?

    private struct Copy: Identifiable {
        let id: URL
        let title: String
        let size: String
    }

    var body: some View {
        List {
            Section {
                Button("Back up now") {
                    work {
                        let backup = try Backup.make(context: modelContext)
                        try await backup.write()
                        list()
                        toast = FancyToast(type: .success, title: "Backed up", message: holdings(backup))
                    }
                }
            } header: {
                Spacer(minLength: 0)
            } footer: {
                Text(
                    "A copy is saved each time you tap Back up now. They're in the Files app under On My iPhone, HabitPanda. Deleting the app deletes them, so share one somewhere else now and then."
                )
            }
            if !copies.isEmpty {
                Section("Copies") {
                    ForEach(copies) { copy in
                        HStack {
                            Button {
                                offer(copy.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(copy.title).foregroundStyle(Constants.Colors.labelText)
                                        .multilineTextAlignment(.leading)
                                    Text(copy.size).font(.footnote).foregroundStyle(Constants.Colors.subText)
                                }
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .accessibilityHint("Asks whether to restore this copy")
                            ShareLink(item: copy.id) {
                                Image(systemName: "square.and.arrow.up")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Share \(copy.title)")
                        }
                        // Two buttons in one row: each takes only its own taps.
                        .buttonStyle(.borderless)
                    }
                    .onDelete(perform: delete)
                }
            }
            Section {
                Button("Restore from a file") { isPicking = true }
            } footer: {
                Text(
                    "Restoring replaces everything in the app. What's here now is kept first, as \(Backup.beforeRestore)."
                )
            }
            Section {
                ShareLink(
                    item: CheckInsExport(container: modelContext.container),
                    preview: SharePreview("HabitPanda check-ins", icon: Image(systemName: "tablecells"))
                ) {
                    Text("Export check-ins as CSV")
                }
            } footer: {
                Text("One line a check-in, for a spreadsheet or another app.")
            }
        }
        .listStyle(.insetGrouped)
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView() } }
        .navigationTitle("Backup")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { list() }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let file): offer(file)
            case .failure(let error): failure = error.localizedDescription
            }
        }
        .alert("Restore this backup?", item: $offered) { backup in
            Button("Replace Everything", role: .destructive) {
                Task { await Restorer.shared.replaceEverything(with: backup, context: modelContext) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text("It holds \(holdings(backup))\(newest(backup)). Everything in the app now is replaced.")
        }
        .alert("Nothing was changed", item: $failure) { _ in
            Button("OK") {}
        } message: { failure in
            Text(failure)
        }
        .toastView(toast: $toast)
    }

    private func list() {
        let before = Backup.folder.appending(path: Backup.beforeRestore)
        let hasBefore = FileManager.default.fileExists(atPath: before.path(percentEncoded: false))
        copies = (Backup.files() + (hasBefore ? [before] : [])).map { file in
            let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            let date = values?.contentModificationDate?.formatted(date: .abbreviated, time: .shortened) ?? ""
            return Copy(
                id: file, title: file == before ? "Before the restore, \(date)" : date,
                size: Int64(values?.fileSize ?? 0).formatted(.byteCount(style: .file)))
        }
    }

    /// A swipe deletes at once, with Undo in the toast.
    private func delete(_ offsets: IndexSet) {
        let deleting = offsets.map { copies[$0] }
        var deleted: [Backup.DeletedFile] = []
        do {
            for copy in deleting { deleted.append(try Backup.delete(copy.id)) }
        } catch {
            toast = FancyToast.errorMessage(error.localizedDescription)
        }
        list()
        guard !deleted.isEmpty else { return }
        let message = deleted.count == 1 ? deleting[0].title : "\(deleted.count) copies"
        toast = .undoable("Deleted", message: message) { putBack(deleted) }
    }

    private func putBack(_ deleted: [Backup.DeletedFile]) {
        do {
            for file in deleted { try file.putBack() }
        } catch {
            toast = FancyToast.errorMessage(error.localizedDescription)
        }
        list()
    }

    private func offer(_ file: URL) {
        work { offered = try await Backup.read(file) }
    }

    private func work(_ job: @escaping () async throws -> Void) {
        isWorking = true
        Task {
            do { try await job() } catch { failure = error.localizedDescription }
            isWorking = false
        }
    }

    private func holdings(_ backup: Backup) -> String {
        "\(count(backup.habits.count, "habit")) and \(count(backup.checkInCount, "check-in"))"
    }

    private func newest(_ backup: Backup) -> String {
        guard let last = backup.habits.flatMap(\.checkIns).map(\.checkInDate).max() else { return "" }
        return ", the last on \(last.formatted(date: .abbreviated, time: .omitted))"
    }

    private func count(_ number: Int, _ noun: String) -> String {
        "\(number) \(noun)\(number == 1 ? "" : "s")"
    }
}

/// The CSV, made when the owner picks where it goes.
private nonisolated struct CheckInsExport: Transferable {
    let container: ModelContainer

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { export in
            let backup = try await MainActor.run { try Backup.make(context: export.container.mainContext) }
            let file = URL.temporaryDirectory.appending(path: "HabitPanda check-ins.csv")
            try backup.csv(calendar: .current).write(to: file, atomically: true, encoding: .utf8)
            return SentTransferredFile(file)
        }
    }
}

#Preview {
    NavigationStack {
        BackupView()
    }
    .modelContainer(.preview)
}
