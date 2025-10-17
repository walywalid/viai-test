//
//  WorkoutVitalView.swift
//  IJAI
//

import SwiftUI

struct WorkoutVitalView: View {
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
                                        Color.red.opacity(0.8),
                                        Color.orange.opacity(0.6)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 200)
                        
                        VStack(spacing: 12) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundColor(.white)
                            
                            Text("VITAL SIGNS")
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
                
                // Vital Signs Section
                VStack(spacing: 20) {
                    VitalRow(title: "Heart Rate", value: "145 bpm", icon: "heart.fill", color: .red)
                    VitalRow(title: "Calories Burned", value: "420 cal", icon: "flame.fill", color: .orange)
                    VitalRow(title: "Average Pace", value: "8:30/km", icon: "speedometer", color: .blue)
                    VitalRow(title: "Elevation Gain", value: "125m", icon: "mountain.2.fill", color: .green)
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
        .navigationTitle("Vital Signs")
    }
}

struct VitalRow: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 30)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
                    .textCase(.uppercase)
                    .tracking(0.5)
                
                Text(value)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
            }
            
            Spacer()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 20)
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
        WorkoutVitalView(workout: sampleWorkouts[0])
    }
}
