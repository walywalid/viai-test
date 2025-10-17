import SwiftUI
import MapKit
import CoreLocation

/// Interactive workout map:
/// 1) Long-press to set destination (or search)
/// 2) Shows user location and can follow camera
/// 3) Draws the workout route polyline
struct WorkoutMapView: View {
    @StateObject private var locationProxy = LiveLocationProxy()

    // iOS 17+ camera position
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)

    // Route the user has actually traveled during this session
    @State private var workoutRoute: [CLLocationCoordinate2D] = []

    // Optional navigation destination + computed route
    @State private var destination: MKMapItem?
    @State private var navPolyline: [CLLocationCoordinate2D] = []

    // Search UI
    @State private var showingSearch = false
    @State private var searchQuery = ""
    @State private var searchResults: [MKMapItem] = []
    @FocusState private var searchFocused: Bool

    // Controls
    @State private var followUser: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            MapReader { proxy in
                Map(position: $camera, interactionModes: .all) {
                    // iOS 17: show the user with a UserAnnotation
                    UserAnnotation()

                    // Workout route (blue)
                    if workoutRoute.count > 1 {
                        MapPolyline(coordinates: workoutRoute)
                            .stroke(.blue, lineWidth: 3)
                    }

                    // Navigation route to destination (green dashed)
                    if navPolyline.count > 1 {
                        MapPolyline(coordinates: navPolyline)
                            .stroke(.green, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                    }

                    // Destination pin
                    if let dest = destination {
                        let c = dest.placemark.coordinate
                        Annotation("Destination", coordinate: c) {
                            ZStack {
                                Circle().fill(.red).frame(width: 12, height: 12)
                                Circle().stroke(.white, lineWidth: 2).frame(width: 14, height: 14)
                            }
                            .shadow(radius: 2)
                        }
                    }
                }
                .onAppear { locationProxy.start() }
                .onDisappear { locationProxy.stop() }

                // Append to workout route when we get a new location
                .onReceive(locationProxy.$coordinate.compactMap { $0 }) { coord in
                    // Add points if moved at least ~5m to reduce noise
                    if let last = workoutRoute.last {
                        if coord.distance(to: last) > 5 { workoutRoute.append(coord) }
                    } else {
                        workoutRoute.append(coord)
                    }

                    // Follow camera to user if enabled
                    if followUser {
                        camera = .region(MKCoordinateRegion(
                            center: coord,
                            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
                        ))
                    }
                }

                // Long-press to set destination by tapping map
                .gesture(
                    LongPressGesture(minimumDuration: 0.35)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onEnded { value in
                            guard case .second(true, let drag?) = value else { return }
                            if let coord = proxy.convert(drag.location, from: .local) {
                                setDestination(MKMapItem(placemark: MKPlacemark(coordinate: coord)))
                            }
                        }
                )
            }

            // Top overlay controls
            HStack {
                Button {
                    followUser.toggle()
                    if followUser, let c = locationProxy.coordinate {
                        camera = .region(MKCoordinateRegion(
                            center: c,
                            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
                        ))
                    }
                } label: {
                    Label(followUser ? "Following" : "Free",
                          systemImage: followUser ? "location.fill" : "location")
                }
                .buttonStyle(.bordered)

                Spacer()

                Button {
                    showingSearch = true
                } label: {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .buttonStyle(.bordered)

                if destination != nil {
                    Button(role: .destructive) {
                        destination = nil
                        navPolyline = []
                    } label: {
                        Label("Clear Dest", systemImage: "xmark.circle")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(8)
            .background(.thinMaterial)
        }
        // Search sheet
        .sheet(isPresented: $showingSearch) {
            NavigationStack {
                VStack(spacing: 0) {
                    HStack {
                        TextField("Search places…", text: $searchQuery)
                            .textFieldStyle(.roundedBorder)
                            .focused($searchFocused)
                        Button("Go") { performSearch() }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding()

                    if searchResults.isEmpty {
                        Text("Type a place name, then tap Go.")
                            .foregroundStyle(.secondary)
                            .padding(.top, 40)
                        Spacer()
                    } else {
                        List {
                            ForEach(searchResults, id: \.self) { item in
                                Button {
                                    setDestination(item)
                                    showingSearch = false
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(item.name ?? "Result").font(.headline)
                                        Text(item.placemark.title ?? "")
                                            .font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Search Destination")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showingSearch = false }
                    }
                }
                .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { searchFocused = true } }
            }
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Helpers

    private func setDestination(_ item: MKMapItem) {
        destination = item
        recalcDirections()
    }

    private func performSearch() {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = q
        if let c = locationProxy.coordinate {
            req.region = MKCoordinateRegion(center: c,
                                            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05))
        }
        MKLocalSearch(request: req).start { resp, _ in
            searchResults = resp?.mapItems ?? []
        }
    }

    private func recalcDirections() {
        navPolyline = []
        guard let dest = destination, let srcCoord = locationProxy.coordinate else { return }
        let src = MKMapItem(placemark: MKPlacemark(coordinate: srcCoord))
        let req = MKDirections.Request()
        req.source = src
        req.destination = dest
        req.transportType = .walking   // or .any / .automobile
        let dir = MKDirections(request: req)
        dir.calculate { resp, _ in
            if let poly = resp?.routes.first?.polyline.coordinates {
                navPolyline = poly
            }
        }
    }
}

// MARK: - LiveLocationProxy
/// Lightweight location manager used only by the map (independent from your LocationService)
final class LiveLocationProxy: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var coordinate: CLLocationCoordinate2D?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 3  // meters
    }

    func start() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            // Optionally surface an error to the user here
            break
        default:
            manager.startUpdatingLocation()
        }
    }

    func stop() {
        manager.stopUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let last = locations.last {
            coordinate = last.coordinate
        }
    }
}

// MARK: - Utilities

private extension CLLocationCoordinate2D {
    func distance(to other: CLLocationCoordinate2D) -> CLLocationDistance {
        let a = CLLocation(latitude: latitude, longitude: longitude)
        let b = CLLocation(latitude: other.latitude, longitude: other.longitude)
        return a.distance(from: b)
    }
}

private extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var coords = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid,
                                              count: Int(pointCount))
        getCoordinates(&coords, range: NSRange(location: 0, length: Int(pointCount)))
        return coords
    }
}
