//
//  StatusStripView.swift
//  IJAI
//

import SwiftUI

struct StatusStripView: View {

    let isConnected: Bool
    let batteryLevel: Int?
    let flowStateText: String
    let lastGestureAt: Date?

    var body: some View {
        HStack(spacing: 14) {

            // Connection
            HStack(spacing: 6) {
                Circle().frame(width: 8, height: 8)
                    .foregroundStyle(isConnected ? .green : .gray)
                Text(isConnected ? "Connected" : "Disconnected")
            }

            Divider()

            // Battery
            HStack(spacing: 6) {
                Image(systemName: "battery.100")
                Text(batteryString(batteryLevel))
            }

            Divider()

            // Flow control
            HStack(spacing: 6) {
                Image(systemName: "arrow.left.and.right")
                Text(flowStateText)
            }

            Divider()

            // Gesture
            HStack(spacing: 6) {
                Image(systemName: "hand.tap")
                Text(gestureString(lastGestureAt))
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private func batteryString(_ v: Int?) -> String {
        guard let v else { return "— %" }
        return "\(v)%"
    }

    private func gestureString(_ date: Date?) -> String {
        guard let d = date else { return "—" }
        let ago = Int(Date().timeIntervalSince(d))
        if ago < 60 { return "\(ago)s ago" }
        let m = ago / 60
        return "\(m)m ago"
    }
}
