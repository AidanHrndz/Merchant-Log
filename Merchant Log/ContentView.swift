//
//  ContentView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

//import SwiftUI
//
//struct ContentView: View {
//    var body: some View {
//        VStack {
//            Image(systemName: "globe")
//                .imageScale(.large)
//                .foregroundStyle(.tint)
//            Text("Hello, world!")
//        }
//        .padding()
//    }
//}
//
//#Preview {
//    ContentView()
//}

import SwiftUI

struct ContentView: View {
    // Empty until the merchant chooses a backup folder (see SettingsView).
    @AppStorage("autoBackupFolderName") private var backupFolderName = ""

    var body: some View {
        TabView {
            ClientListView()
                .tabItem {
                    Label("Clients", systemImage: "person.2.fill")
                }

            CategoriesView()
                .tabItem {
                    Label("Categories", systemImage: "tag.fill")
                }

            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "chart.bar.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .badge(backupFolderName.isEmpty ? 1 : 0)   // red dot = "set up your backup"

        }
        .accentColor(.green)
    }
}
