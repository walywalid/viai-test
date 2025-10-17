//
//  CardDetailFullScreenView.swift
//  IJAI
//

import SwiftUI

struct CardDetailFullScreenView: View {
    let cardType: CardType
    let selectedWorkout: WorkoutData?
    let selectedTest: TestingData?
    let selectedResearch: ResearchData?
    let onDismiss: () -> Void
    
    @State private var selectedTab = 0
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging = false
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background
                LinearGradient(
                    colors: [Color.black, Color.gray.opacity(0.3), Color.black],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Custom Navigation Bar
                    HStack {
                        Button(action: onDismiss) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(.primary)
                                .frame(width: 44, height: 44)
                                .background(
                                    Circle()
                                        .fill(.ultraThinMaterial)
                                        .overlay(
                                            Circle()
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
                        
                        Spacer()
                        
                        Text(navigationTitle)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        // Invisible spacer to center the title
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .medium))
                            .opacity(0)
                            .frame(width: 44, height: 44)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    
                    // Tab View Content
                    TabView(selection: $selectedTab) {
                        // Workout tabs
                        if cardType == .workout, let workout = selectedWorkout {
                            WorkoutDetailView(workout: workout)
                                .tag(0)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "doc.text")
                                            .font(.system(size: 16))
                                        Text("Summary")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            WorkoutVitalView(workout: workout)
                                .tag(1)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "heart.fill")
                                            .font(.system(size: 16))
                                        Text("Vital")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            WorkoutInsightsView(workout: workout)
                                .tag(2)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "lightbulb.fill")
                                            .font(.system(size: 16))
                                        Text("Insights")
                                            .font(.system(size: 10))
                                    }
                                }
                        }
                        
                        // Testing tabs
                        if cardType == .testing, let test = selectedTest {
                            TestingDetailView(test: test)
                                .tag(0)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "doc.text.fill")
                                            .font(.system(size: 16))
                                        Text("Results")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            TestingView()
                                .tag(1)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "chart.line.uptrend.xyaxis")
                                            .font(.system(size: 16))
                                        Text("Trends")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            TestingView()
                                .tag(2)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "chart.bar.xaxis")
                                            .font(.system(size: 16))
                                        Text("Compare")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            TestingView()
                                .tag(3)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "lightbulb.fill")
                                            .font(.system(size: 16))
                                        Text("Insights")
                                            .font(.system(size: 10))
                                    }
                                }
                        }
                        
                        // Research tabs
                        if cardType == .research, let research = selectedResearch {
                            ResearchDetailView(research: research)
                                .tag(0)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "chart.bar.doc.horizontal")
                                            .font(.system(size: 16))
                                        Text("Data")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            ResearchView()
                                .tag(1)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "doc.plaintext.fill")
                                            .font(.system(size: 16))
                                        Text("Findings")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            ResearchView()
                                .tag(2)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "list.bullet.clipboard.fill")
                                            .font(.system(size: 16))
                                        Text("Method")
                                            .font(.system(size: 10))
                                    }
                                }
                            
                            ResearchView()
                                .tag(3)
                                .tabItem { 
                                    VStack(spacing: 2) {
                                        Image(systemName: "target")
                                            .font(.system(size: 16))
                                        Text("Impact")
                                            .font(.system(size: 10))
                                    }
                                }
                        }
                    }
                }
            }
            .navigationBarHidden(true)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        // Only respond to left-edge swipes
                        if value.startLocation.x < 20 && value.translation.width > 0 {
                            isDragging = true
                            dragOffset = min(value.translation.width, 100)
                        }
                    }
                    .onEnded { value in
                        if isDragging {
                            if value.translation.width > 100 || value.predictedEndTranslation.width > 200 {
                                // Dismiss if swiped far enough
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    onDismiss()
                                }
                            } else {
                                // Snap back
                                withAnimation(.spring()) {
                                    dragOffset = 0
                                }
                            }
                            isDragging = false
                        }
                    }
            )
            .offset(x: dragOffset)
            .opacity(isDragging ? 1.0 - (Double(dragOffset) / 200.0) : 1.0)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
    
    private var navigationTitle: String {
        switch cardType {
        case .workout:
            return selectedWorkout?.title ?? "Workout"
        case .testing:
            return selectedTest?.title ?? "Testing"
        case .research:
            return selectedResearch?.title ?? "Research"
        }
    }
}

#Preview {
    CardDetailFullScreenView(
        cardType: .workout,
        selectedWorkout: sampleWorkouts[0],
        selectedTest: nil,
        selectedResearch: nil,
        onDismiss: {}
    )
}
