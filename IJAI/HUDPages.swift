//
//  HUDPages.swift
//  IJAI
//

import Foundation

enum HUDItem: String, CaseIterable, Identifiable, Codable {
    case time, distance, pace, speed, heartRate
    var id: String { rawValue }
    var title: String {
        switch self {
        case .time: return "Time"
        case .distance: return "Distance"
        case .pace: return "Pace"
        case .speed: return "Speed"
        case .heartRate: return "Heart Rate"
        }
    }
}

struct HUDPage: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    /// Exactly 4 slots (top → bottom)
    var slots: [HUDItem] = [.time, .distance, .pace, .heartRate]
    var isActive: Bool = true
}
