//
//  DevicesView.swift
//  IJAI
//

import SwiftUI
import UIKit

struct DevicesView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "eyeglasses")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)

                Text("ActiveLook Glasses")
                    .font(.title2.bold())

                Text("Connection UI lives in the Glasses tab. This screen is a lightweight alias so the project builds cleanly without legacy properties.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                NavigationLink {
                    GlassesView().environmentObject(model)
                } label: {
                    Label("Open Glasses Page", systemImage: "arrow.right.circle.fill")
                }
                .buttonStyle(.borderedProminent)

                Button {
                    openBluetoothSettings()
                } label: {
                    Label("Bluetooth Settings", systemImage: "gearshape")
                }
                .buttonStyle(.bordered)

                Spacer()
            }
            .padding()
            .navigationTitle("Devices")
        }
    }

    private func openBluetoothSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
