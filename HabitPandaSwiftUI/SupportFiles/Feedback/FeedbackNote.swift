import Foundation

/// One capture as it is kept: `<stamp>.png` beside `<stamp>.md` in `Documents/Feedback`, where the Files app
/// shows them and `make feedback` copies them to the Mac. A capture whose screen was left out is the note alone.
/// Taken from WorkoutPanda's feedback capture, 2026-12-10.
nonisolated enum FeedbackNote {
    static let folder = URL.documentsDirectory.appending(path: "Feedback")

    /// How many captures are on the phone.
    static func count(in folder: URL = folder) -> Int {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path())) ?? []).count { $0.hasSuffix(".md") }
    }

    /// Writes the picture, if there is one, and the note. The stamp is local time, so the files sort in the order they
    /// were taken and read like the clock on the screenshot.
    @discardableResult
    static func save(
        comment: String, context: String, picture: Data?, at date: Date, timeZone: TimeZone = .current,
        in folder: URL = folder
    ) throws -> String {
        let stamp = date.formatted(
            Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day()
                .time(includingFractionalSeconds: false).timeSeparator(.omitted))
        let comment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try picture?.write(to: folder.appending(path: "\(stamp).png"), options: .atomic)
        let text = "# \(stamp)\n\n\(comment.isEmpty ? noComment : comment)\n\n\(context)\n"
        try Data(text.utf8).write(to: folder.appending(path: "\(stamp).md"), options: .atomic)
        return stamp
    }

    private static let noComment = "(no comment)"

    /// A capture already on the phone: its stamp and the comment as it was typed.
    struct Saved: Identifiable, Hashable, Sendable {
        var stamp: String
        var comment: String
        var id: String { stamp }
    }

    /// The captures on the phone, newest first, so that a thought that comes later can be added to the one it
    /// belongs to.
    static func saved(in folder: URL = folder) -> [Saved] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        return names.filter { $0.hasSuffix(".md") }.sorted(by: >).compactMap { name in
            let stamp = String(name.dropLast(3))
            return parts(stamp, in: folder).map { Saved(stamp: stamp, comment: $0.comment) }
        }
    }

    /// Rewrites a capture's comment. Where the owner was and the data as it stood are kept as captured.
    static func setComment(_ comment: String, stamp: String, in folder: URL = folder) throws {
        guard let parts = parts(stamp, in: folder) else { throw CocoaError(.fileNoSuchFile) }
        let comment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = "# \(stamp)\n\n\(comment.isEmpty ? noComment : comment)\(parts.context)"
        try Data(text.utf8).write(to: folder.appending(path: "\(stamp).md"), options: .atomic)
    }

    /// Removes a capture: its note and its picture.
    static func remove(stamp: String, in folder: URL = folder) {
        for suffix in ["md", "png"] {
            try? FileManager.default.removeItem(at: folder.appending(path: "\(stamp).\(suffix)"))
        }
    }

    /// A note as its comment and everything after it. The context starts at the first heading.
    private static func parts(_ stamp: String, in folder: URL) -> (comment: String, context: String)? {
        guard let text = try? String(contentsOf: folder.appending(path: "\(stamp).md"), encoding: .utf8),
            text.hasPrefix("# \(stamp)\n\n")
        else { return nil }
        let body = text.dropFirst(stamp.count + 4)
        let split = body.range(of: "\n\n## ")?.lowerBound ?? body.endIndex
        let comment = String(body[..<split]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (comment == noComment ? "" : comment, split == body.endIndex ? "\n" : String(body[split...]))
    }

    /// `make feedback` leaves this beside the captures once it has checked that each one arrived whole on the
    /// Mac: a name, a tab and a size on each line, then a last line "end".
    static let receipt = "pulled.txt"

    /// Deletes the captures the Mac has, and nothing else. A file goes only when its name and its size are
    /// both on a finished receipt, so a capture made during the copy, or one that changed since, stays.
    @discardableResult
    static func removePulled(in folder: URL = folder) -> Int {
        let list = folder.appending(path: receipt)
        guard let text = try? String(contentsOf: list, encoding: .utf8) else { return 0 }
        var lines = text.split(separator: "\n")
        // Still being written: leave it for the next look.
        guard lines.popLast() == "end" else { return 0 }
        var removed = 0
        for line in lines {
            let parts = line.split(separator: "\t")
            guard parts.count == 2, let size = Int(parts[1]), !parts[0].contains("/"),
                parts[0].hasSuffix(".png") || parts[0].hasSuffix(".md")
            else { continue }
            let file = folder.appending(path: String(parts[0]))
            guard (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize == size else { continue }
            if (try? FileManager.default.removeItem(at: file)) != nil { removed += 1 }
        }
        try? FileManager.default.removeItem(at: list)
        return removed
    }
}
