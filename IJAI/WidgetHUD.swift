//
//  WidgetHUD.swift
//  IJAI
//
//  Created by Samuel Boniface on 13/08/2025.
//

//
//  WidgetHUD.swift
//  IJAI
//
//  Optional helper to render the HUD using ActiveLook Widgets.
//  Requires supported firmware. Use alongside your page-based HUD.
//

import Foundation

#if canImport(ActiveLookSDK)
import ActiveLookSDK
#endif

enum WidgetSkin {
    case compact
    case roomy
}

struct WidgetHUD {

    #if canImport(ActiveLookSDK)
    static func render(glasses g: Glasses,
                       hr: Int,
                       paceMinPerKm: Double,
                       distKm: Double,
                       elapsed: TimeInterval,
                       brightness: Int? = nil,
                       skin: WidgetSkin = .compact) {

        // Luma (optional)
        if let b = brightness { g.luma(level: UInt8(max(1, min(15, b)))) }

        // Convert values
        let hrText = "\(max(0, hr))"
        let paceText = paceString(paceMinPerKm)
        let distText = String(format: "%.2f", distKm)
        let timeText = timeString(elapsed)

        // Layout positions (bottom-right anchored per widget API)
        // Tweak these to taste; they look good on ENGO 2.
        let size: WidgetSize = (skin == .compact) ? .half : .large

        // Row 1
        g.widgetData(size: size, x: 300, y: 40,  imgId: 1, valueType: .number, unit: "bpm", shownValue: hrText)
        g.widgetData(size: size, x: 590, y: 40,  imgId: 2, valueType: .duration_ms, unit: "pace", shownValue: paceText)

        // Row 2
        g.widgetData(size: size, x: 300, y: 95,  imgId: 3, valueType: .number, unit: "km", shownValue: distText)
        g.widgetData(size: size, x: 590, y: 95,  imgId: 4, valueType: .duration_hms, unit: "", shownValue: timeText)
    }
    #endif

    // MARK: helpers

    private static func paceString(_ paceMinPerKm: Double) -> String {
        guard paceMinPerKm > 0, paceMinPerKm.isFinite else { return "--:--" }
        let totalSec = Int((paceMinPerKm * 60).rounded())
        let mm = totalSec / 60
        let ss = totalSec % 60
        return String(format: "%d:%02d", mm, ss)
    }

    private static func timeString(_ elapsed: TimeInterval) -> String {
        let s = Int(elapsed)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }
}
