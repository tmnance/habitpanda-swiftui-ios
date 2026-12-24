//
//  SettingsView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/5/22.
//

import SwiftData
import SwiftUI

/// The links, Backup with the date of the last copy, and the version. Debug builds have Admin too.
struct SettingsView: View {
    @State private var lastCopy: Date?

    var body: some View {
        List {
            Section {
                WebsiteRow(title: "Website", address: "https://habitpanda.app")
                WebsiteRow(title: "Privacy Policy", address: "https://habitpanda.app/privacy")
                WebsiteRow(title: "Contact Us", address: "https://habitpanda.app")
            }
            .settingsCard()
            Section {
                let date = BackupWords.lastCopy(lastCopy, now: .now, calendar: .current, locale: .current)
                NavigationLink {
                    BackupView()
                } label: {
                    LabeledContent {
                        Text(date)
                            .foregroundStyle(.smallText)
                    } label: {
                        Text("Backup")
                            .foregroundStyle(.text)
                    }
                }
                .accessibilityLabel("Backup")
                .accessibilityValue(date)
            } footer: {
                SettingsNote(BackupWords.lastCopyNote(lastCopy))
            }
            .settingsCard()
            #if DEBUG
                Section {
                    NavigationLink {
                        AdminView()
                    } label: {
                        Text("Admin")
                            .foregroundStyle(.text)
                    }
                } footer: {
                    SettingsNote("Debug builds only.")
                }
                .settingsCard()
            #endif
            Section {
            } footer: {
                SettingsNote(AppVersion.text(infoDictionary: Bundle.main.infoDictionary))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .settingsPage("Settings")
        // Again on the way back from Backup.
        .onAppear { lastCopy = Backup.lastCopyDate() }
    }
}

/// A row that leaves the app for a page of the website, which its arrow says.
private struct WebsiteRow: View {
    let title: String
    let address: String

    var body: some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Text(title)
                        .foregroundStyle(.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "arrow.up.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.smallText)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

// MARK: - What Settings and Backup share

/// A line under a card.
struct SettingsNote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.smallText)
    }
}

extension View {
    /// The system's grouped list in the theme's colors, with its title in the app's title type. The navigation title
    /// names the screen for VoiceOver and the back button.
    func settingsPage(_ title: String) -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(.page)
            .environment(\.defaultMinListRowHeight, Constants.minTappableDimension + 8)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text(title)
                        .titleStyle(.bar)
                        .foregroundStyle(.text)
                }
            }
    }

    /// The rows of a section, as a card.
    func settingsCard() -> some View {
        listRowBackground(Color.card)
            .listRowSeparatorTint(.hairline)
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .modelContainer(.preview)
    .fontDesign(.rounded)
}
