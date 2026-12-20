import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Back Up Now, the copies kept, Restore, and the CSV export. A restore replaces everything, so it says what the file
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
                Button("Back Up Now") {
                    work {
                        let backup = try Backup.make(context: modelContext)
                        try await backup.write()
                        list()
                        toast = .done("Backed Up", BackupWords.holdings(backup, locale: .current))
                    }
                }
                .fontWeight(.semibold)
            } footer: {
                SettingsNote(
                    "A copy is saved each time you tap Back Up Now. They're in the Files app under On My iPhone, HabitPanda. Deleting the app deletes them."
                )
            }
            .settingsCard()
            if !copies.isEmpty {
                Section {
                    ForEach(copies) { copy in
                        row(copy)
                    }
                } header: {
                    Text("Copies")
                        .font(.headline)
                        .foregroundStyle(.text)
                        .textCase(nil)
                }
                .settingsCard()
            }
            Section {
                Button("Restore from a File") { isPicking = true }
                    .fontWeight(.semibold)
            } footer: {
                SettingsNote(
                    "Restoring replaces everything in the app. What's here now is kept first, as \(Backup.beforeRestore)."
                )
            }
            .settingsCard()
            Section {
                ShareLink(
                    item: CheckInsExport(container: modelContext.container),
                    preview: SharePreview("HabitPanda check-ins", icon: Image(systemName: "tablecells"))
                ) {
                    Text("Export Check-Ins as CSV")
                        .fontWeight(.semibold)
                }
            } footer: {
                SettingsNote("One line a check-in, for a spreadsheet or another app.")
            }
            .settingsCard()
        }
        .settingsPage("Backup")
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView() } }
        .onAppear { list() }
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let file): offer(file)
            case .failure(let error): failure = error.localizedDescription
            }
        }
        .alert("Restore This Backup?", item: $offered) { backup in
            Button("Replace Everything", role: .destructive) {
                Task { await Restorer.shared.replaceEverything(with: backup, context: modelContext) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text(BackupWords.restoreQuestion(backup, calendar: .current, locale: .current))
        }
        .alert("Nothing Was Changed", item: $failure) { _ in
            Button("OK") {}
        } message: { failure in
            Text(failure)
        }
        .toastView(toast: $toast)
    }

    /// A copy: its date and size, which offer to restore it, and Share. A swipe deletes it.
    private func row(_ copy: Copy) -> some View {
        HStack(spacing: 8) {
            Button {
                offer(copy.id)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.title)
                        .foregroundStyle(.text)
                        .multilineTextAlignment(.leading)
                    Text(copy.size)
                        .font(.footnote)
                        .foregroundStyle(.smallText)
                }
                .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension, alignment: .leading)
                .contentShape(.rect)
            }
            .accessibilityHint("Asks whether to restore this copy")
            ShareLink(item: copy.id) {
                Image(systemName: "square.and.arrow.up")
                    .frame(
                        minWidth: Constants.minTappableDimension, minHeight: Constants.minTappableDimension
                    )
                    .contentShape(.rect)
            }
            .accessibilityLabel("Share \(copy.title)")
        }
        // Two buttons in one row: each takes only its own taps.
        .buttonStyle(.borderless)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", role: .destructive) {
                delete(copy)
            }
            .tint(.deleteSwipe)
        }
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
    private func delete(_ copy: Copy) {
        do {
            let deleted = try Backup.delete(copy.id)
            toast = .removed("Deleted", copy.title) { putBack(deleted) }
        } catch {
            toast = .failed("Couldn't Delete", error.localizedDescription)
        }
        list()
    }

    private func putBack(_ deleted: Backup.DeletedFile) {
        do {
            try deleted.putBack()
        } catch {
            toast = .failed("Couldn't Put Back", error.localizedDescription)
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
    .fontDesign(.rounded)
}
