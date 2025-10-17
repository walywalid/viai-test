import SwiftUI

// MARK: - Data Models

struct WorkoutData: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let date: String
    let duration: String
    let distance: String
    let type: String
    let sourceRecordId: UUID? // Reference to the original WorkoutRecord ID
}

struct TestingData: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let date: String
    let duration: String
    let result: String
    let type: String
}

struct ResearchData: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let date: String
    let duration: String
    let findings: String
    let category: String
}

// MARK: - Sample Data

let sampleWorkouts = [
    WorkoutData(title: "Central Park Loop", date: "Today", duration: "45 min", distance: "5.2 km", type: "Running", sourceRecordId: nil),
    WorkoutData(title: "Hudson River Trail", date: "Yesterday", duration: "30 min", distance: "3.1 km", type: "Walking", sourceRecordId: nil),
    WorkoutData(title: "Brooklyn Bridge Circuit", date: "2 days ago", duration: "60 min", distance: "8.7 km", type: "Cycling", sourceRecordId: nil),
    WorkoutData(title: "Prospect Park Hills", date: "3 days ago", duration: "52 min", distance: "6.8 km", type: "Running", sourceRecordId: nil),
    WorkoutData(title: "East River Esplanade", date: "4 days ago", duration: "38 min", distance: "4.3 km", type: "Walking", sourceRecordId: nil)
]

let sampleTests = [
    TestingData(title: "VO2 Max Assessment", date: "Today", duration: "25 min", result: "52.3 ml/kg/min", type: "Cardio"),
    TestingData(title: "Lactate Threshold Test", date: "Yesterday", duration: "35 min", result: "165 bpm", type: "Cardio"),
    TestingData(title: "Functional Movement Screen", date: "3 days ago", duration: "20 min", result: "16/21", type: "Physio"),
    TestingData(title: "Balance & Stability", date: "4 days ago", duration: "15 min", result: "Excellent", type: "Physio"),
    TestingData(title: "Muscle Strength Test", date: "5 days ago", duration: "30 min", result: "Above Average", type: "Physio"),
    TestingData(title: "Flexibility Assessment", date: "6 days ago", duration: "18 min", result: "Good", type: "Physio")
]

let sampleResearch = [
    ResearchData(title: "VO2 Max Correlation Study", date: "Today", duration: "2 hours", findings: "Strong correlation with performance", category: "Cardio"),
    ResearchData(title: "Injury Prevention Analysis", date: "Yesterday", duration: "1.5 hours", findings: "Movement patterns identified", category: "Physio"),
    ResearchData(title: "Recovery Optimization", date: "4 days ago", duration: "3 hours", findings: "Sleep quality impact confirmed", category: "Recovery"),
    ResearchData(title: "Training Load Monitoring", date: "5 days ago", duration: "2.5 hours", findings: "Optimal load zones defined", category: "Performance"),
    ResearchData(title: "Biomechanics Assessment", date: "6 days ago", duration: "1.8 hours", findings: "Efficiency improvements noted", category: "Physio")
]

// MARK: - Main View

struct HomePagesView: View {
    @EnvironmentObject var model: AppModel
    @Binding var expandedCardType: CardType?
    @Binding var isCardExpanded: Bool
    @Binding var selectedWorkout: WorkoutData?
    @Binding var selectedTest: TestingData?
    @Binding var selectedResearch: ResearchData?
    @StateObject private var weatherService = WeatherService()
    @ObservedObject private var workoutStore = WorkoutStore.shared
    
    private var currentDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: Date())
    }
    
    private var recentWorkouts: [WorkoutData] {
        let recentRecords = workoutStore.records.suffix(5).reversed() // Get last 5 workouts
        return recentRecords.map { record in
            WorkoutData(
                title: {
                    if let notes = record.notes, !notes.isEmpty {
                        return notes
                    } else {
                        return "Workout Session"
                    }
                }(),
                date: formatWorkoutDate(record.date),
                duration: formatDuration(record.duration),
                distance: String(format: "%.2f km", record.distanceKm),
                type: "Running",
                sourceRecordId: record.id
            )
        }
    }
    
    private func formatWorkoutDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            formatter.dateStyle = .medium
            return formatter.string(from: date)
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        let seconds = Int(duration) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    var body: some View {
            ScrollView {
                VStack(spacing: 32) {
                    // Header
                    VStack(spacing: 8) {
                        Text("VIAI")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        HStack(spacing: 12) {
                            // Date
                            HStack(spacing: 6) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.7))
                                Text(currentDate)
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.7))
                            }
                            
                            // Weather
                            HStack(spacing: 6) {
                                if weatherService.isLoading {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                        .foregroundColor(.white.opacity(0.7))
                                } else {
                                    Image(systemName: weatherService.weatherIcon)
                                        .font(.system(size: 14))
                                        .foregroundColor(.white.opacity(0.7))
                                }
                                
                                Text(weatherService.weatherText)
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                    }
                    .padding(.top, 20)
                    
                    // Recent Workouts Section
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            Text("Recent Workouts")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            Button("See More") {
                                // Navigate to workout history
                            }
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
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
                        .padding(.horizontal, 20)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                if recentWorkouts.isEmpty {
                                    // Empty state
                                    VStack(spacing: 12) {
                                        Image(systemName: "figure.run")
                                            .font(.system(size: 40))
                                            .foregroundColor(.white.opacity(0.6))
                                        
                                        Text("No workouts yet")
                                            .font(.headline)
                                            .foregroundColor(.white)
                                        
                                        Text("Start your first workout to see it here")
                                            .font(.caption)
                                            .foregroundColor(.white.opacity(0.7))
                                            .multilineTextAlignment(.center)
                                    }
                                    .frame(width: 300, height: 220)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16)
                                            .fill(.ultraThinMaterial)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 16)
                                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                            )
                                    )
                                } else {
                                    ForEach(recentWorkouts, id: \.id) { workout in
                                        WorkoutCard(workout: workout) {
                                            selectedWorkout = workout
                                        }
                                            .frame(width: 300, height: 220)
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 20)
                            .padding(.bottom, 20)
                        }
                    }
                    
                    // Recent Testing Section
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            Text("Recent Testing")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            Button("See More") {
                                // Navigate to testing history
                            }
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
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
                        .padding(.horizontal, 20)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(sampleTests, id: \.id) { test in
                                    TestingCard(test: test) {
                                        selectedTest = test
                                    }
                                        .frame(width: 300, height: 220)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 20)
                            .padding(.bottom, 20)
                        }
                    }
                    
                    // Recent Research Section
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            Text("Recent Research")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            Button("See More") {
                                // Navigate to research history
                            }
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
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
                        .padding(.horizontal, 20)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(sampleResearch, id: \.id) { research in
                                    ResearchCard(research: research) {
                                        selectedResearch = research
                                    }
                                        .frame(width: 300, height: 220)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 20)
                            .padding(.bottom, 20)
                        }
                    }
                    
                    Spacer(minLength: 20)
                }
            }
            .background(
                LinearGradient(
                    colors: [Color.black, Color.gray.opacity(0.3), Color.black],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        .onChange(of: selectedWorkout) { _, newValue in
            if newValue != nil {
                withAnimation(.easeInOut(duration: 0.3)) {
                    expandedCardType = .workout
                    isCardExpanded = true
                }
            }
        }
        .onChange(of: selectedTest) { _, newValue in
            if newValue != nil {
                withAnimation(.easeInOut(duration: 0.3)) {
                    expandedCardType = .testing
                    isCardExpanded = true
                }
            }
        }
        .onChange(of: selectedResearch) { _, newValue in
            if newValue != nil {
                withAnimation(.easeInOut(duration: 0.3)) {
                    expandedCardType = .research
                    isCardExpanded = true
                }
            }
        }
        .onAppear {
            weatherService.fetchCurrentWeather()
        }
    }
}

// MARK: - Card Components

struct WorkoutCard: View {
    let workout: WorkoutData
    let onTap: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Card Image/Icon Area
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.blue.opacity(0.8),
                                Color.purple.opacity(0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 120)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 16,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 16
                        )
                    )
                
                VStack(spacing: 8) {
                    Image(systemName: workout.type == "Running" ? "figure.run" : 
                                   workout.type == "Walking" ? "figure.walk" : 
                                   workout.type == "Cycling" ? "bicycle" : "figure.strengthtraining")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundColor(.white)
                    
                    Text(workout.type.uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.2))
                        )
                }
            }
            
            // Card Content
            VStack(alignment: .leading, spacing: 8) {
                Text(workout.title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Text(workout.date)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.duration)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Text("Duration")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(workout.distance)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Text("Distance")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(16)
        }
                            .background(
            ZStack {
                // Liquid glass background
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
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
            }
        )
        .onTapGesture {
            onTap()
        }
    }
}

struct TestingCard: View {
    let test: TestingData
    let onTap: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Card Image/Icon Area
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.green.opacity(0.8),
                                Color.mint.opacity(0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 120)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 16,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 16
                        )
                    )
                
                VStack(spacing: 8) {
                    Image(systemName: test.type == "Cardio" ? "heart.fill" : 
                                   test.type == "Physio" ? "figure.flexibility" : "stethoscope")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundColor(.white)
                    
                    Text(test.type.uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.2))
                        )
                }
            }
            
            // Card Content
            VStack(alignment: .leading, spacing: 8) {
                Text(test.title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Text(test.date)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(test.duration)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Text("Duration")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(test.result)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Text("Result")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(16)
        }
                            .background(
            ZStack {
                // Liquid glass background
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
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
            }
        )
        .onTapGesture {
            onTap()
        }
    }
}

struct ResearchCard: View {
    let research: ResearchData
    let onTap: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Card Image/Icon Area
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.purple.opacity(0.8),
                                Color.pink.opacity(0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 120)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 16,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 16
                        )
                    )
                
                VStack(spacing: 8) {
                    Image(systemName: research.category == "Cardio" ? "heart.circle.fill" : 
                                   research.category == "Physio" ? "figure.flexibility" : 
                                   research.category == "Recovery" ? "moon.fill" : 
                                   research.category == "Performance" ? "chart.line.uptrend.xyaxis" : "book.closed")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundColor(.white)
                    
                    Text(research.category.uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.2))
                        )
                }
            }
            
            // Card Content
            VStack(alignment: .leading, spacing: 8) {
                Text(research.title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                Text(research.date)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(research.duration)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Text("Duration")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(research.findings)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Text("Findings")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(16)
        }
        .background(
            ZStack {
                // Liquid glass background
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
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
            }
        )
        .onTapGesture {
            onTap()
        }
    }
}

// MARK: - Detail Views

struct WorkoutDetailView: View {
    let workout: WorkoutData
    @ObservedObject private var workoutStore = WorkoutStore.shared
    @State private var showingEditSheet = false
    @State private var editingName = ""
    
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
                                        Color.blue.opacity(0.8),
                                        Color.purple.opacity(0.6)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 200)
                        
                        VStack(spacing: 12) {
                            Image(systemName: workout.type == "Running" ? "figure.run" : 
                                           workout.type == "Walking" ? "figure.walk" : 
                                           workout.type == "Cycling" ? "bicycle" : "figure.strengthtraining")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundColor(.white)
                            
                            Text(workout.type.uppercased())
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
                
                // Details Section
                VStack(spacing: 20) {
                    DetailRow(title: "Date", value: workout.date, icon: "calendar")
                    DetailRow(title: "Duration", value: workout.duration, icon: "clock")
                    DetailRow(title: "Distance", value: workout.distance, icon: "mappin.and.ellipse")
                    DetailRow(title: "Type", value: workout.type, icon: "figure.run")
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
        .navigationTitle(workout.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edit") {
                    editingName = workout.title
                    showingEditSheet = true
                }
                .foregroundColor(.blue)
                .disabled(workout.sourceRecordId == nil) // Disable for sample workouts
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            NavigationView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Workout Name")
                            .font(.headline)
                        
                        TextField("Enter workout name", text: $editingName)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .autocorrectionDisabled()
                    }
                    
                    Spacer()
                }
                .padding()
                .navigationTitle("Edit Workout")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Cancel") {
                            showingEditSheet = false
                        }
                    }
                    
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Save") {
                            if let recordId = workout.sourceRecordId {
                                workoutStore.updateWorkoutName(recordId: recordId, newName: editingName)
                            }
                            showingEditSheet = false
                        }
                        .fontWeight(.semibold)
                        .disabled(editingName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }
}

struct TestingDetailView: View {
    let test: TestingData
    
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
                                        Color.green.opacity(0.8),
                                        Color.mint.opacity(0.6)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 200)
                        
                        VStack(spacing: 12) {
                            Image(systemName: test.type == "Cardio" ? "heart.fill" : 
                                           test.type == "Physio" ? "figure.flexibility" : "stethoscope")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundColor(.white)
                            
                            Text(test.type.uppercased())
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Text(test.title)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                }
                
                // Details Section
                VStack(spacing: 20) {
                    DetailRow(title: "Date", value: test.date, icon: "calendar")
                    DetailRow(title: "Duration", value: test.duration, icon: "clock")
                    DetailRow(title: "Result", value: test.result, icon: "checkmark.circle")
                    DetailRow(title: "Type", value: test.type, icon: "testtube.2")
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
        .navigationTitle(test.title)
    }
}

struct ResearchDetailView: View {
    let research: ResearchData
    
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
                                        Color.pink.opacity(0.6)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 200)
                        
                        VStack(spacing: 12) {
                            Image(systemName: research.category == "Cardio" ? "heart.circle.fill" : 
                                           research.category == "Physio" ? "figure.flexibility" : 
                                           research.category == "Recovery" ? "moon.fill" : 
                                           research.category == "Performance" ? "chart.line.uptrend.xyaxis" : "book.closed")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundColor(.white)
                            
                            Text(research.category.uppercased())
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Text(research.title)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                }
                
                // Details Section
                VStack(spacing: 20) {
                    DetailRow(title: "Date", value: research.date, icon: "calendar")
                    DetailRow(title: "Duration", value: research.duration, icon: "clock")
                    DetailRow(title: "Findings", value: research.findings, icon: "lightbulb")
                    DetailRow(title: "Category", value: research.category, icon: "book.closed")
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
        .navigationTitle(research.title)
    }
}

struct DetailRow: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.white.opacity(0.7))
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
    HomePagesView(
        expandedCardType: .constant(nil), 
        isCardExpanded: .constant(false),
        selectedWorkout: .constant(nil),
        selectedTest: .constant(nil),
        selectedResearch: .constant(nil)
    )
    .environmentObject(AppModel())
}