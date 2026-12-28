import CoreGraphics

/// Where a toast is on a screen, and where the panda stands on it to cheer. A toast is as wide as a card, 16 from each
/// side, just above the lowest thing that stays in view (`docs/THEME-GUIDELINES.md`, Toasts and Celebrating a Check-In).
struct ToastPlace: Equatable {
    /// From the side of the screen to the toast.
    static let margin: CGFloat = 16
    /// How far the panda's feet are below the toast's top edge, in front of it.
    static let pandaFeet: CGFloat = 6

    /// From what's under the toast up to it: the tab bar, Finish Up, the keyboard, or the foot of a sheet.
    let lift: CGFloat
    /// The cheering panda's width, and how far it is from the toast's right side.
    var pandaWidth: CGFloat = 70
    var pandaInset: CGFloat = 112
    /// How far up from what's under the toast the screen's right side is empty, for the panda to stand there, and how far
    /// in it is then.
    var sideRoom: CGFloat = 0
    static let sideInset: CGFloat = 25

    /// Above the tab bar. The panda is clear of the grid's column for today.
    static let aboveTabBar = ToastPlace(lift: 30)
    /// Above Finish Up, which stays in reach, and under the words of what's next. The panda is where the one beside them
    /// was, which steps aside for it, once the lowest ring is clear of it: `room` is how far that is above Finish Up. Over
    /// a list that goes on under the message, it's where it is on the grid.
    static func aboveFinishUp(room: CGFloat = 0) -> ToastPlace {
        ToastPlace(lift: 8, sideRoom: room)
    }
    /// The same place once Finish Up, which was this high, is gone: the day's last habit was answered, and what says so is
    /// still up. It stays there, so Undo doesn't move away from a finger.
    static func whereFinishUpWas(height: CGFloat) -> ToastPlace {
        ToastPlace(lift: aboveFinishUp().lift + height, sideRoom: .infinity)
    }
    /// Above the tab bar on a habit's page, with a smaller panda in the corner, clear of the count's words.
    static let onHabitPage = ToastPlace(lift: 30, pandaWidth: 56, pandaInset: 4)
    /// Above the foot of a sheet, or the keyboard while it's up.
    static let inSheet = ToastPlace(lift: 16)

    /// Where the panda goes, from the upper right corner of a toast this high: up, but for its feet, and in from the side.
    func pandaOffset(toastHeight: CGFloat) -> CGSize {
        let up = CutPaper.panda(.cheering).height(atWidth: pandaWidth) - Self.pandaFeet
        let fitsAtTheSide = lift + toastHeight + up <= sideRoom
        return CGSize(width: fitsAtTheSide ? -Self.sideInset : -pandaInset, height: -up)
    }

    /// Whether the panda is on the toast: after a check-in worth a cheer, and not at the accessibility text sizes, where
    /// the toast is tall and what's above it is needed.
    static func hasPanda(_ toast: FancyToast, isAccessibilitySize: Bool) -> Bool {
        toast.celebration != nil && !isAccessibilitySize
    }
}
