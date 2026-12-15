//
//  TimeWindowShortDisplayView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 8/6/25.
//

import SwiftData
import SwiftUI

struct TimeWindowShortDisplayView: View {
    /// In their order: `Habit.orderedTimeWindows`.
    let timeWindows: [TimeWindow]

    var body: some View {
        Group {
            if !timeWindows.isEmpty {
                Text(timeWindows.map(\.displayEmoji).joined(separator: ""))
                    .padding(.vertical, 4)
                    .font(.system(size: 16))
                    .minimumScaleFactor(0.2)
                    .allowsTightening(true).lineLimit(1)
            } else {
                Text("All Day")
                    .font(.system(size: 14))
                    .minimumScaleFactor(0.2)
                    .allowsTightening(true).lineLimit(1)
                    .foregroundStyle(Constants.Colors.labelText)
                    .padding(3)
                    .background(Constants.Colors.tint2)
                    .clipShape(.rect(cornerRadius: 4))
            }
        }
    }
}

#Preview {
    let modelContext = ModelContainer.preview.mainContext
    let timeWindows = (try? TimeWindow.getAll(context: modelContext)) ?? []

    VStack(spacing: 20) {
        ForEach(0..<timeWindows.count, id: \.self) { i in
            TimeWindowShortDisplayView(
                timeWindows: Array(timeWindows[..<i])
            )
        }
    }
    .modelContainer(.preview)
}
