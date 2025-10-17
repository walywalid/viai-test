//
//  CardTypes.swift
//  IJAI
//

import Foundation

enum CardType: String, CaseIterable, Identifiable {
    case workout, testing, research
    
    var id: String { rawValue }
}

enum TabAction: String, CaseIterable, Identifiable {
    // Workout details
    case workoutStats, workoutRoute, workoutAnalysis, workoutHistory
    
    // Testing details
    case testResults, testTrends, testComparison, testInsights
    
    // Research details
    case researchData, researchFindings, researchMethodology, researchImpact
    
    // Universal actions
    case back, home, search, filter
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .workoutStats: return "chart.bar.fill"
        case .workoutRoute: return "map.fill"
        case .workoutAnalysis: return "chart.line.uptrend.xyaxis"
        case .workoutHistory: return "clock.arrow.circlepath"
        case .testResults: return "doc.text.fill"
        case .testTrends: return "chart.line.uptrend.xyaxis"
        case .testComparison: return "chart.bar.xaxis"
        case .testInsights: return "lightbulb.fill"
        case .researchData: return "database.fill"
        case .researchFindings: return "doc.plaintext.fill"
        case .researchMethodology: return "list.bullet.clipboard.fill"
        case .researchImpact: return "target"
        case .back: return "chevron.left"
        case .home: return "house"
        case .search: return "magnifyingglass"
        case .filter: return "line.3.horizontal.decrease"
        }
    }
    
    var title: String {
        switch self {
        case .workoutStats: return "Stats"
        case .workoutRoute: return "Route"
        case .workoutAnalysis: return "Analysis"
        case .workoutHistory: return "History"
        case .testResults: return "Results"
        case .testTrends: return "Trends"
        case .testComparison: return "Compare"
        case .testInsights: return "Insights"
        case .researchData: return "Data"
        case .researchFindings: return "Findings"
        case .researchMethodology: return "Method"
        case .researchImpact: return "Impact"
        case .back: return "Back"
        case .home: return "Home"
        case .search: return "Search"
        case .filter: return "Filter"
        }
    }
}

func actionsForCardType(_ cardType: CardType) -> [TabAction] {
    switch cardType {
    case .workout:
        return [.workoutStats, .workoutRoute, .workoutAnalysis, .workoutHistory]
    case .testing:
        return [.testResults, .testTrends, .testComparison, .testInsights]
    case .research:
        return [.researchData, .researchFindings, .researchMethodology, .researchImpact]
    }
}
