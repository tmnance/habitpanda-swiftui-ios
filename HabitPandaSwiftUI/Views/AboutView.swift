//
//  AboutView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/5/22.
//

import CoreData
import SwiftUI

struct AboutView: View {
    var body: some View {
        ZStack {
            List {
                Section {
                    if let websiteURL = URL(string: "https://habitpanda.app") {
                        aboutRow {
                            Link("Website", destination: websiteURL)
                        }
                    }
                    if let privacyURL = URL(string: "https://habitpanda.app/privacy") {
                        aboutRow {
                            Link("Privacy Policy", destination: privacyURL)
                        }
                    }
                    if let contactURL = URL(string: "https://habitpanda.app") {
                        aboutRow {
                            Link("Contact Us", destination: contactURL)
                        }
                    }
                } header: {
                    Spacer(minLength: 0)
                }
                #if DEBUG
                    Section {
                        ZStack {
                            NavigationLink("Admin") {
                                AdminView()
                            }
                            .opacity(0)
                            aboutRow {
                                Text("Admin")
                            }
                        }
                    }
                #endif
            }
            .listStyle(.insetGrouped)
            .foregroundStyle(Constants.Colors.labelText)
            Text(getVersionText())
                .font(.system(size: 17.0))
                .foregroundStyle(Constants.Colors.subText)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(20)
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder func aboutRow<V: View>(content: () -> V) -> some View {
        HStack {
            content()
            Spacer()
            Image(systemName: "chevron.forward")
                .font(.system(size: 14.0, weight: .bold))
                .opacity(0.25)
        }
    }

    func getVersionText() -> String {
        guard let dictionary = Bundle.main.infoDictionary,
            let version = dictionary["CFBundleShortVersionString"] as? String
        else {
            return "v1.0"
        }

        return "v\(version)"
    }
}

#Preview {
    NavigationStack {
        AboutView()
    }
    .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
