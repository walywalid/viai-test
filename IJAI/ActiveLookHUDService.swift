import Foundation
import Combine

// MARK: - Custom Centered HUD Layout with ALooK Icons
class ActiveLookHUDService: ObservableObject {
    
    // MARK: - Constants
    private let fontId: UInt8 = 3 // ALooK Font 3 for large legible text
    private let glyphWidth: UInt16 = 12 // pixels per character for Font 3
    private let lineHeight: UInt16 = 16 // line height in pixels
    private let screenWidth: UInt16 = 304
    private let screenHeight: UInt16 = 128
    
    // MARK: - Layout Constants
    private let iconSize: UInt16 = 28 // ALooK icons are 28x28
    private let iconTextGap: UInt16 = 4 // gap between icon and text
    private let rowSpacing: UInt16 = 20 // vertical spacing between rows
    private let rightMargin: UInt16 = 10 // right margin from screen edge
    private let bottomMargin: UInt16 = 10 // bottom margin from screen edge
    private let columnGap: UInt16 = 40 // gap between left/right columns
    
    // MARK: - Icon IDs (ALooK)
    private let chronoIconId: UInt8 = 8      // Time (chrono)
    private let altitudeIconId: UInt8 = 2    // Elevation (altitude)
    private let paceAvgIconId: UInt8 = 17     // Average pace
    private let distanceIconId: UInt8 = 9    // Distance
    
    // MARK: - State
    @Published var isConfigured = false
    
    private var activeLook: ActiveLookService?
    
    // MARK: - Initialization
    init(activeLookService: ActiveLookService) {
        self.activeLook = activeLookService
    }
    
    // MARK: - Core Functions
    
    /// Configure visual assets and fonts
    func configureVisualAssets() {
        guard let activeLook = activeLook else { return }
        
        // Ensure ALooK config is loaded and selected
        activeLook.cfgSet("ALooK")
        
        isConfigured = true
        print("✅ ActiveLook HUD Service configured with ALooK assets")
    }
    
    /// Apply ghost glyphs for numeric stability
    private func applyGhostGlyphs(_ text: String) -> String {
        var result = text
        
        // Replace digits with '$' for consistent digit width
        result = result.replacingOccurrences(of: "[0-9]", with: "$", options: .regularExpression)
        // Replace punctuation with '&' for consistent punctuation width
        result = result.replacingOccurrences(of: "[:,.]", with: "&", options: .regularExpression)
        
        return result
    }
    
    /// Calculate right-aligned X position for icon + text combination
    private func rightAlignedX(iconSize: UInt16, textWidth: UInt16, gap: UInt16) -> UInt16 {
        let totalWidth = iconSize + gap + textWidth
        return screenWidth - totalWidth - rightMargin
    }
    
    /// Calculate right-aligned X position for text only
    private func rightAlignedTextX(textWidth: UInt16) -> UInt16 {
        return screenWidth - textWidth - rightMargin
    }
    
    /// Clear the entire screen
    func clearScreen() {
        activeLook?.clear()
        print("Screen cleared.")
    }
    
    /// Show countdown (3, 2, 1, Go!)
    func showCountdown(completion: @escaping () -> Void) {
        guard let activeLook = activeLook else {
            completion()
            return
        }
        
        let countdownSteps: [(String, UInt16)] = [
            ("Countdown:", screenHeight - bottomMargin - (lineHeight + 6) * 4),
            ("3", screenHeight - bottomMargin - (lineHeight + 6) * 3),
            ("2", screenHeight - bottomMargin - (lineHeight + 6) * 2),
            ("1", screenHeight - bottomMargin - (lineHeight + 6) * 1),
            ("Go!", screenHeight - bottomMargin)
        ]
        
        var stepIndex = 0
        
        func showNextStep() {
            guard stepIndex < countdownSteps.count else {
                completion()
                return
            }
            
            let (text, y) = countdownSteps[stepIndex]
            let textWidth = glyphWidth * UInt16(text.count)
            let x = rightAlignedTextX(textWidth: textWidth)
            
            // Clear screen and draw countdown text
            activeLook.clear()
            activeLook.drawText(x: x, y: y, fontId: fontId, text: text)
            
            stepIndex += 1
            
            // Schedule next step after 1 second
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                showNextStep()
            }
        }
        
        showNextStep()
    }
    
    /// Render the custom layout with icons positioned in bottom-right corner
    func renderCustomLayout(time: String, elevation: String, pace: String, distance: String) {
        guard let activeLook = activeLook, isConfigured else { return }
        
        // Clear screen first
        activeLook.clear()
        
        // Apply ghost glyphs for stable width calculation
        let ghostTime = applyGhostGlyphs(time)
        let ghostElevation = applyGhostGlyphs(elevation)
        let ghostPace = applyGhostGlyphs(pace)
        let ghostDistance = applyGhostGlyphs(distance)
        
        // Calculate text widths using ghost glyphs for consistent positioning
        let timeWidth = glyphWidth * UInt16(ghostTime.count)
        let elevationWidth = glyphWidth * UInt16(ghostElevation.count)
        let paceWidth = glyphWidth * UInt16(ghostPace.count)
        let distanceWidth = glyphWidth * UInt16(ghostDistance.count)
        
        // Calculate Y positions from bottom up
        let bottomY = screenHeight - bottomMargin
        let midBottomY = bottomY - (lineHeight + rowSpacing)
        let topBottomY = midBottomY - (lineHeight + rowSpacing)
        let topY = topBottomY - (lineHeight + rowSpacing)
        
        // Row 1 (BOTTOM): Time with chrono icon - rightmost
        let timeX = rightAlignedX(iconSize: iconSize, textWidth: timeWidth, gap: iconTextGap)
        activeLook.drawIcon(x: timeX, y: bottomY, iconId: chronoIconId)
        activeLook.drawText(x: timeX + iconSize + iconTextGap, y: bottomY, fontId: fontId, text: time)
        
        // Row 2 (SECOND FROM BOTTOM): Elevation with altitude icon - rightmost
        let elevationX = rightAlignedX(iconSize: iconSize, textWidth: elevationWidth, gap: iconTextGap)
        activeLook.drawIcon(x: elevationX, y: midBottomY, iconId: altitudeIconId)
        activeLook.drawText(x: elevationX + iconSize + iconTextGap, y: midBottomY, fontId: fontId, text: elevation)
        
        // Row 3 (THIRD FROM BOTTOM): Two columns - Pace (left) and Distance (right)
        // Left column: Pace with pace-avg icon
        let paceX = rightAlignedX(iconSize: iconSize, textWidth: paceWidth, gap: iconTextGap) - columnGap / 2
        activeLook.drawIcon(x: paceX, y: topBottomY, iconId: paceAvgIconId)
        activeLook.drawText(x: paceX + iconSize + iconTextGap, y: topBottomY, fontId: fontId, text: pace)
        
        // Right column: Distance with distance icon
        let distanceX = rightAlignedX(iconSize: iconSize, textWidth: distanceWidth, gap: iconTextGap) + columnGap / 2
        activeLook.drawIcon(x: distanceX, y: topBottomY, iconId: distanceIconId)
        activeLook.drawText(x: distanceX + iconSize + iconTextGap, y: topBottomY, fontId: fontId, text: distance)
        
        print("✅ Bottom-right layout rendered: \(time), \(elevation), \(pace), \(distance)")
    }
    
    /// Start workout with countdown then custom layout
    func startWorkout(selectedMetrics: [String]) {
        guard let activeLook = activeLook, isConfigured else { return }
        
        showCountdown {
            // After countdown, start rendering the custom layout
            self.renderCustomLayout(
                time: "00:00:00",
                elevation: "0 m",
                pace: "0:00 /km",
                distance: "0.00 km"
            )
        }
    }
}

// MARK: - ActiveLookService Helper Methods
extension ActiveLookService {
    
    /// Draw text at specific coordinates
    func drawText(x: UInt16, y: UInt16, fontId: UInt8, text: String) {
        let cmds: [ALCommand] = [
            .init(kind: .text(x: Int(x), y: Int(y), font: Int(fontId), opt: 15, str: text))
        ]
        send(commands: cmds)
    }
    
    /// Draw icon at specific coordinates
    func drawIcon(x: UInt16, y: UInt16, iconId: UInt8) {
        #if canImport(ActiveLookSDK)
        // Use the public send method to send icon display commands
        let cmds: [ALCommand] = [
            .init(kind: .imgDisplay(id: Int(iconId), x: Int(x), y: Int(y)))
        ]
        send(commands: cmds)
        #endif
        print("Draw icon \(iconId) at (\(x), \(y))")
    }
}
