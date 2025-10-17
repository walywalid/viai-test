//
//  ContentView.swift
//  IJAI
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        TabView {
            WorkoutView()
                .tabItem { Label("Workout", systemImage: "figure.run") }

            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }

            GlassesView()
                .tabItem { Label("Glasses", systemImage: "eyeglasses") }

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
