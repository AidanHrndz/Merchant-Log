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
        }
        .accentColor(.green)
    }
}
