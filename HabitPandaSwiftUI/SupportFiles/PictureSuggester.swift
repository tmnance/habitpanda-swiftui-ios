import Foundation
import FoundationModels
import OSLog

/// What suggests a picture for a name the table of words can't decide on (`PictureWords`): Apple's model on the phone,
/// which nothing leaves. A test's answers from a list, and the simulator's never answers.
protocol PictureSession: AnyObject {
    /// Gets ready before the first name, so its answer is as quick as the next one's.
    func warm()
    /// What it says for a name, which should be one emoji and may not be. One name at a time.
    func reply(to name: String) async throws -> String
}

/// One form's suggestions: it asks its session for the newest name alone. The form makes one, warms it as it opens, and
/// asks for each `PictureField.Ask`.
final class PictureSuggester {
    private let session: any PictureSession
    private var asking: Task<String?, Never>?

    init(session: any PictureSession) {
        self.session = session
    }

    /// For the app's form. The simulator, and so a preview, never asks: its answers would be the Mac's.
    static func forForm() -> PictureSuggester {
        #if targetEnvironment(simulator)
            PictureSuggester(session: NoPictureSession())
        #else
            PictureSuggester(session: ModelPictureSession())
        #endif
    }

    func warm() {
        session.warm()
    }

    /// The emoji for a name, or nil with none to give: the model is off, refuses, fails, or says something else. Asking
    /// for another name, or canceling the task that asked, ends this one with nil.
    func emoji(for name: String) async -> String? {
        let before = asking
        before?.cancel()
        let asking = Task { () -> String? in
            // A session takes one name at a time, and a canceled one takes a moment to stop.
            _ = await before?.value
            guard !Task.isCancelled else { return nil }
            do {
                let reply = try await session.reply(to: name)
                return Task.isCancelled ? nil : HabitPicture.answered(reply)
            } catch {
                if !Task.isCancelled {
                    // Not the error's own words, which can hold the name.
                    let error = error as NSError
                    Logger.pictures.notice(
                        "No picture suggested: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
                }
                return nil
            }
        }
        self.asking = asking
        return await withTaskCancellationHandler {
            await asking.value
        } onCancel: {
            asking.cancel()
        }
    }
}

/// Apple's content tagging model, in one session. The instructions stay and each name is asked as if it were the first,
/// so no answer leans on the one before it and none takes longer than the last.
final class ModelPictureSession: PictureSession {
    /// The model's answer. The tagging model answers a plain question with tags, "hydration, routine", so it's given
    /// this to fill in.
    @Generable(description: "The picture for a habit")
    nonisolated struct Answer {
        @Guide(description: "One emoji that fits the habit.")
        var emoji: String
    }

    struct Unavailable: Error {}

    private static let instructions = """
        You choose the picture for a habit in a habit tracker: the one emoji that shows best what the habit's name is \
        about. Always answer with an emoji character, never with words. "Water the plants" is 🪴. "Read before bed" is \
        📖. "Pay bills" is 🧾. "Quit smoking" is 🚭.
        """
    /// The likeliest answer, so a name gets the same one each time. The longest emoji fits.
    private static let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 48)

    private var session: LanguageModelSession?

    func warm() {
        guard session == nil else { return }
        let model = SystemLanguageModel(useCase: .contentTagging)
        guard model.isAvailable else { return }
        session = LanguageModelSession(model: model, instructions: Self.instructions)
        session?.prewarm()
    }

    func reply(to name: String) async throws -> String {
        // It can't be asked, or its transcript changed, while it still answers.
        if session?.isResponding == true { session = nil }
        warm()
        guard let session else { throw Unavailable() }
        // The first entry is the instructions.
        session.transcript = Transcript(entries: session.transcript.prefix(1))
        return try await session.respond(to: "Habit: \(name)", generating: Answer.self, options: Self.options)
            .content.emoji
    }
}

/// Suggests nothing.
final class NoPictureSession: PictureSession {
    func warm() {}
    func reply(to name: String) async throws -> String { "" }
}
