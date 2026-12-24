import Combine
import SwiftUI

extension View {
    /// Draws the sky of the hour behind a screen, from the top of the phone to its foot, under the bars. Put it on
    /// what fills the screen, where `.background(.page)` would go, outside anything that scrolls.
    ///
    /// The sky follows the clock, light and dark, and the phone's size by itself. It keeps the hour in a view of its
    /// own, so a new hour redraws nothing in front of it, and nothing in front of it redraws the sky. Small words right
    /// on it, and not on a card, take `.skySmallText`.
    ///
    /// - Parameters:
    ///   - screen: Which screen it is, for the horizon's height and where the sun stands.
    ///   - horizon: How far below the top bar the grid or the first card starts, for a screen where that isn't
    ///     `SkyScreen.horizon`, as when larger text makes what's above it taller. Not something that changes as the
    ///     screen scrolls: each new value draws the sky again.
    ///   - calendar: The phone's calendar, where it is. A test gives its own.
    ///   - now: The moment it is. A test, or a preview of another hour, gives its own.
    func skyBackground(
        _ screen: SkyScreen, horizon: CGFloat? = nil, calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) -> some View {
        background {
            SkyBackground(screen: screen, horizon: horizon ?? screen.horizon, calendar: calendar, now: now)
        }
    }
}

private struct SkyBackground: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var sky: ShownSky
    /// How many times the phone's clock or time zone changed, each of which moves when the next sky is due.
    @State private var clockChanges = 0

    let screen: SkyScreen
    let horizon: CGFloat
    let calendar: Calendar
    let now: () -> Date

    init(screen: SkyScreen, horizon: CGFloat, calendar: Calendar, now: @escaping () -> Date) {
        self.screen = screen
        self.horizon = horizon
        self.calendar = calendar
        self.now = now
        sky = ShownSky(SkyHour(at: now(), calendar: calendar))
    }

    var body: some View {
        let wait = Wait(scenePhase: scenePhase, clockChanges: clockChanges)
        GeometryReader { geometry in
            let horizon = geometry.safeAreaInsets.top + horizon
            ZStack {
                // Whole, under the new one, so the page never shows through the two.
                if let lastHour = sky.lastHour {
                    SkyDrawing(hour: lastHour, screen: screen, horizon: horizon)
                        .transition(.identity)
                }
                SkyDrawing(hour: sky.hour, screen: screen, horizon: horizon)
                    .id(sky.hour)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // Before the screen is drawn, as the task below isn't: when its tab or the app comes back, or the clock changes.
        .onAppear { show(.afresh) }
        .onChange(of: wait) { show(.afresh) }
        .task(id: wait) { await followTheHour() }
        // Someone set the clock, or daylight saving did.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            clockChanges += 1
        }
        // A new time zone, which Foundation posts on whatever thread noticed it.
        .onReceive(
            NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange).receive(on: DispatchQueue.main)
        ) { _ in
            NSTimeZone.resetSystemTimeZone()
            clockChanges += 1
        }
    }

    /// What ends a wait for the next sky and starts another.
    private struct Wait: Equatable {
        let scenePhase: ScenePhase
        let clockChanges: Int
    }

    /// Sleeps until the next sky is due and fades it in, for as long as the screen is up. Not in the background, where a
    /// sleep would end as the app comes back, and fade the last sky out in front of whoever opened it.
    private func followTheHour() async {
        guard scenePhase != .background else { return }
        while !Task.isCancelled {
            let moment = now()
            let next = SkyHour.nextChange(after: moment, calendar: calendar)
            do {
                try await Task.sleep(for: .seconds(next.timeIntervalSince(moment)))
            } catch {
                return
            }
            show(.whenDue)
        }
    }

    /// Shows the sky of the hour. Nothing in a fade moves, so it's the same with Reduce Motion.
    private func show(_ reading: ShownSky.Reading) {
        let sky = sky.at(SkyHour(at: now(), calendar: calendar), reading)
        guard sky != self.sky else { return }
        if sky.fadesIn {
            withAnimation(.easeInOut(duration: 1.5)) {
                self.sky = sky
            } completion: {
                self.sky.endFade()
            }
        } else {
            // Not even with the animation of what brought the screen back.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { self.sky = sky }
        }
    }
}

// MARK: - Previews

#Preview("Morning, light", traits: .fixedLayout(width: 402, height: 874)) {
    SkyDrawing(hour: .morning, screen: .habit, horizon: SkyScreen.habit.drawnHorizon)
}

#Preview("Afternoon, light", traits: .fixedLayout(width: 402, height: 874)) {
    SkyDrawing(hour: .afternoon, screen: .habit, horizon: SkyScreen.habit.drawnHorizon)
}

#Preview("Evening, light", traits: .fixedLayout(width: 402, height: 874)) {
    SkyDrawing(hour: .evening, screen: .habit, horizon: SkyScreen.habit.drawnHorizon)
}

#Preview("Morning, dark", traits: .fixedLayout(width: 402, height: 874)) {
    SkyDrawing(hour: .morning, screen: .habit, horizon: SkyScreen.habit.drawnHorizon)
        .preferredColorScheme(.dark)
}

#Preview("Afternoon, dark", traits: .fixedLayout(width: 402, height: 874)) {
    SkyDrawing(hour: .afternoon, screen: .habit, horizon: SkyScreen.habit.drawnHorizon)
        .preferredColorScheme(.dark)
}

#Preview("Evening, dark", traits: .fixedLayout(width: 402, height: 874)) {
    SkyDrawing(hour: .evening, screen: .habit, horizon: SkyScreen.habit.drawnHorizon)
        .preferredColorScheme(.dark)
}

#Preview("Behind a screen") {
    NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading) {
                    Text("Deep work block").titleStyle(.page)
                    Text("Afternoon").font(.subheadline).foregroundStyle(.skySmallText)
                }
                .padding(.horizontal, 20)
                .frame(height: SkyScreen.habit.horizon, alignment: .center)
                ForEach(0..<3) { _ in
                    RoundedRectangle(cornerRadius: 26)
                        .fill(.card)
                        .frame(height: 240)
                        .padding(.bottom, 56)
                }
                .padding(.horizontal, 16)
            }
        }
        .skyBackground(.habit)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button("Edit") {} }
        }
    }
    .foregroundStyle(.text)
    .fontDesign(.rounded)
}
