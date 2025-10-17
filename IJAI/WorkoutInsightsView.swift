//
//  WorkoutInsightsView.swift
//  IJAI
//

import SwiftUI

struct WorkoutInsightsView: View {
    let workout: WorkoutData
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header Section
                VStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.purple.opacity(0.8),
                                        Color.blue.opacity(0.6)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 200)
                        
                        VStack(spacing: 12) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundColor(.white)
                            
                            Text("AI INSIGHTS")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Text(workout.title)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                }
                
                // Insights Section
                VStack(spacing: 20) {
                    InsightCard(
                        title: "Performance Analysis",
                        description: "Your pace was 12% faster than your average for this route. Great improvement!",
                        icon: "chart.line.uptrend.xyaxis",
                        color: .green
                    )
                    
                    InsightCard(
                        title: "Recovery Recommendation",
                        description: "Based on your heart rate zones, consider a light recovery session tomorrow.",
                        icon: "heart.circle.fill",
                        color: .blue
                    )
                    
                    InsightCard(
                        title: "Training Suggestion",
                        description: "Your endurance is improving. Try adding 5 minutes to your next run.",
                        icon: "target",
                        color: .orange
                    )
                    
                    InsightCard(
                        title: "Nutrition Tip",
                        description: "Replenish with 20g protein and 40g carbs within 30 minutes post-workout.",
                        icon: "leaf.fill",
                        color: .mint
                    )
                }
                .padding(.horizontal, 20)
                
                Spacer(minLength: 50)
            }
            .padding(.top, 20)
        }
        .background(
            LinearGradient(
                colors: [Color.black, Color.gray.opacity(0.3), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("AI Insights")
    }
}

struct InsightCard: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                    .frame(width: 30)
                
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                
                Spacer()
            }
            
            Text(description)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.8))
                .lineLimit(nil)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.2),
                                    Color.clear,
                                    Color.white.opacity(0.1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
        )
    }
}

#Preview {
    NavigationStack {
        WorkoutInsightsView(workout: sampleWorkouts[0])
    }
}
