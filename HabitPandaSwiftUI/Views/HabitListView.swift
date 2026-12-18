//
//  HabitListView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

/// The All Habits tab: the grid, from 30 days ago through today, moving along at each new day.
struct HabitListView: View {
    static let daysToDisplay = 30

    @Environment(Router.self) private var router
    @State private var currentDate = Date().stripTime()

    var body: some View {
        let startDate = Calendar.current.date(
            byAdding: .day,
            value: -1 * (HabitListView.daysToDisplay - 1),
            to: currentDate
        )!
        let endDate = currentDate
        @Bindable var router = router

        NavigationStack(path: $router.path) {
            HabitListCheckInGridView(startDate: startDate, endDate: endDate)
                .onNewDay {
                    withAnimation {
                        currentDate = Date().stripTime()
                    }
                }
        }
    }
}

#Preview {
    NavigationStack {
        HabitListView()
    }
    .modelContainer(.preview)
    .environment(Router())
}
