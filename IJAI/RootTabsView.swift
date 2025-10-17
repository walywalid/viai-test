import SwiftUI

struct RootTabsView: View {
    @State private var showingSearch = false
    @State private var showingV = false
    @State private var expandedCardType: CardType? = nil
    @State private var isCardExpanded: Bool = false
    @State private var selectedWorkout: WorkoutData? = nil
    @State private var selectedTest: TestingData? = nil
    @State private var selectedResearch: ResearchData? = nil
    
    var body: some View {
        ZStack {
            // Main TabView
            TabView {
                NavigationStack {
                    HomePagesView(
                        expandedCardType: $expandedCardType, 
                        isCardExpanded: $isCardExpanded,
                        selectedWorkout: $selectedWorkout,
                        selectedTest: $selectedTest,
                        selectedResearch: $selectedResearch
                    )
                }
                .tabItem { 
                    VStack(spacing: 2) {
                        Image(systemName: "house")
                            .font(.system(size: 16))
                        Text("Home")
                            .font(.system(size: 10))
                    }
                }
                GlassesView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "eyeglasses")
                                .font(.system(size: 16))
                            Text("Devices")
                                .font(.system(size: 10))
                        }
                    }
                WorkoutView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "figure.run")
                                .font(.system(size: 16))
                            Text("Workout")
                                .font(.system(size: 10))
                        }
                    }
            }
            
            
            // Overlay buttons aligned with tab bar
            VStack {
                Spacer()
                HStack {
                    // Search button on the left
                    Button(action: { showingSearch = true }) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 14))
                            .foregroundColor(.primary)
                            .frame(width: 32, height: 32)
                            .background(VIAITheme.cardBG, in: Circle())
                    }
                    .padding(.leading, isCardExpanded ? -50 : 12)
                    .opacity(isCardExpanded ? 0 : 1)
                    .animation(.easeInOut(duration: 0.3), value: isCardExpanded)
                    
                    Spacer()
                    
                    // V button on the right
                    Button(action: { showingV = true }) {
                        Text("V")
                            .font(.system(size: 14))
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                            .frame(width: 32, height: 32)
                            .background(VIAITheme.cardBG, in: Circle())
                    }
                    .padding(.trailing, isCardExpanded ? -50 : 12)
                    .opacity(isCardExpanded ? 0 : 1)
                    .animation(.easeInOut(duration: 0.3), value: isCardExpanded)
                }
                .padding(.bottom, isCardExpanded ? 60 : 8) // Adjust for contextual tab bar
            }
        }
        .sheet(isPresented: $showingSearch) {
            SearchView()
        }
        .sheet(isPresented: $showingV) {
            VView()
        }
        .overlay {
            if isCardExpanded, let cardType = expandedCardType {
                CardDetailFullScreenView(
                    cardType: cardType,
                    selectedWorkout: selectedWorkout,
                    selectedTest: selectedTest,
                    selectedResearch: selectedResearch,
                    onDismiss: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            expandedCardType = nil
                            isCardExpanded = false
                            selectedWorkout = nil
                            selectedTest = nil
                            selectedResearch = nil
                        }
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
                .zIndex(1)
            }
        }
    }
    
    private func getTabIcon(for index: Int) -> String {
        guard let cardType = expandedCardType else { return "" }
        let actions = actionsForCardType(cardType)
        guard index < actions.count else { return "" }
        return actions[index].icon
    }
    
    private func getTabTitle(for index: Int) -> String {
        guard let cardType = expandedCardType else { return "" }
        let actions = actionsForCardType(cardType)
        guard index < actions.count else { return "" }
        return actions[index].title
    }
    
    
    private func handleTabAction(_ action: TabAction) {
        switch action {
        case .back:
            // Navigate back - this will be handled by the navigation system
            withAnimation(.easeInOut(duration: 0.3)) {
                expandedCardType = nil
                isCardExpanded = false
            }
        case .home:
            // Navigate to home
            withAnimation(.easeInOut(duration: 0.3)) {
                expandedCardType = nil
                isCardExpanded = false
            }
        case .workoutStats:
            // Show detailed workout statistics
            print("Showing workout stats")
        case .workoutRoute:
            // Show workout route on map
            print("Showing workout route")
        case .workoutAnalysis:
            // Show workout performance analysis
            print("Showing workout analysis")
        case .workoutHistory:
            // Show workout history
            print("Showing workout history")
        case .testResults:
            // Show detailed test results
            print("Showing test results")
        case .testTrends:
            // Show test trends over time
            print("Showing test trends")
        case .testComparison:
            // Show test comparison
            print("Showing test comparison")
        case .testInsights:
            // Show test insights
            print("Showing test insights")
        case .researchData:
            // Show research data
            print("Showing research data")
        case .researchFindings:
            // Show research findings
            print("Showing research findings")
        case .researchMethodology:
            // Show research methodology
            print("Showing research methodology")
        case .researchImpact:
            // Show research impact
            print("Showing research impact")
        case .search, .filter:
            // Handle search/filter
            print("\(action)")
        }
    }
}

// MARK: - Contextual Tab Bar

struct ContextualTabBar: View {
    let cardType: CardType
    let selectedWorkout: WorkoutData?
    let selectedTest: TestingData?
    let selectedResearch: ResearchData?
    let onAction: (TabAction) -> Void
    @State private var selectedTab = 0
    
    var body: some View {
        VStack(spacing: 0) {
            // Return Button
            HStack {
                Button(action: {
                    onAction(.back)
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .medium))
                        Text("Back")
                            .font(.system(size: 16, weight: .medium))
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(.ultraThinMaterial)
                    )
                }
                .padding(.leading, 16)
                .padding(.top, 8)
                
                Spacer()
            }
            
            TabView(selection: $selectedTab) {
            // Workout contextual tabs
            if cardType == .workout, let workout = selectedWorkout {
                WorkoutDetailView(workout: workout)
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 16))
                            Text("Summary")
                                .font(.system(size: 10))
                        }
                    }
                WorkoutVitalView(workout: workout)
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 16))
                            Text("Vital")
                                .font(.system(size: 10))
                        }
                    }
                WorkoutInsightsView(workout: workout)
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 16))
                            Text("Insights")
                                .font(.system(size: 10))
                        }
                    }
            }
            
            // Testing contextual tabs
            if cardType == .testing, let test = selectedTest {
                TestingDetailView(test: test)
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "doc.text.fill")
                                .font(.system(size: 16))
                            Text("Results")
                                .font(.system(size: 10))
                        }
                    }
                TestingView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 16))
                            Text("Trends")
                                .font(.system(size: 10))
                        }
                    }
                TestingView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "chart.bar.xaxis")
                                .font(.system(size: 16))
                            Text("Compare")
                                .font(.system(size: 10))
                        }
                    }
                TestingView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 16))
                            Text("Insights")
                                .font(.system(size: 10))
                        }
                    }
            }
            
            // Research contextual tabs
            if cardType == .research, let research = selectedResearch {
                ResearchDetailView(research: research)
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "database.fill")
                                .font(.system(size: 16))
                            Text("Data")
                                .font(.system(size: 10))
                        }
                    }
                ResearchView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "doc.plaintext.fill")
                                .font(.system(size: 16))
                            Text("Findings")
                                .font(.system(size: 10))
                        }
                    }
                ResearchView()
                    .tabItem { 
                        VStack(spacing: 2) {
                            Image(systemName: "list.bullet.clipboard.fill")
                                .font(.system(size: 16))
                            Text("Method")
                                .font(.system(size: 10))
                        }
                    }
                ResearchView()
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
        .onAppear {
            print("Contextual tab bar appeared for \(cardType)")
        }
    }
}

// MARK: - Placeholder Views

struct SearchView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack {
                Text("Search")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Search functionality coming soon")
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct VView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack {
                Text("V")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("V functionality coming soon")
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            .padding()
            .navigationTitle("V")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
