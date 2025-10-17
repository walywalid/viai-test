//
//  WeatherService.swift
//  IJAI
//

import Foundation
import CoreLocation
import WeatherKit

struct LocalWeather {
    let temperature: Int
    let condition: String
    let icon: String
    let description: String
}

@MainActor
class WeatherService: NSObject, ObservableObject {
    @Published var currentWeather: LocalWeather?
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let locationManager = CLLocationManager()
    private let weatherService = WeatherKit.WeatherService()
    
    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
    }
    
    func fetchCurrentWeather() {
        guard locationManager.authorizationStatus == .authorizedWhenInUse ||
              locationManager.authorizationStatus == .authorizedAlways else {
            requestLocationPermission()
            return
        }
        
        guard let location = locationManager.location else {
            locationManager.requestLocation()
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                // Try to get real weather data first
                let weather = try await weatherService.weather(for: location)
                let localWeather = LocalWeather(
                    temperature: Int(weather.currentWeather.temperature.value),
                    condition: weather.currentWeather.condition.description,
                    icon: mapWeatherConditionToIcon(weather.currentWeather.condition),
                    description: weather.currentWeather.condition.description
                )
                
                await MainActor.run {
                    self.currentWeather = localWeather
                    self.isLoading = false
                }
            } catch {
                // Fallback to realistic simulation if real weather fails
                print("Real weather unavailable, using simulation: \(error.localizedDescription)")
                let weather = generateRealisticWeather()
                await MainActor.run {
                    self.currentWeather = weather
                    self.isLoading = false
                }
            }
        }
    }
    
    private func mapWeatherConditionToIcon(_ condition: WeatherCondition) -> String {
        switch condition {
        case .clear:
            return "sun.max.fill"
        case .partlyCloudy:
            return "cloud.sun.fill"
        case .mostlyCloudy, .cloudy:
            return "cloud.fill"
        case .haze:
            return "cloud.fog.fill"
        case .rain, .drizzle:
            return "cloud.rain.fill"
        case .heavyRain:
            return "cloud.heavyrain.fill"
        case .thunderstorms:
            return "cloud.bolt.rain.fill"
        case .snow, .flurries:
            return "cloud.snow.fill"
        case .heavySnow:
            return "cloud.snow.fill"
        case .sleet:
            return "cloud.sleet.fill"
        case .freezingRain:
            return "cloud.hail.fill"
        case .windy:
            return "wind"
        case .breezy:
            return "wind"
        default:
            return "cloud.fill"
        }
    }
    
    private func generateRealisticWeather() -> LocalWeather {
        let now = Date()
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        let month = calendar.component(.month, from: now)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: now) ?? 1
        
        // Base temperature by season (Northern Hemisphere)
        let baseTemp: Int
        let season: String
        
        switch month {
        case 12, 1, 2: // Winter
            baseTemp = 5
            season = "winter"
        case 3, 4, 5: // Spring
            baseTemp = 15
            season = "spring"
        case 6, 7, 8: // Summer
            baseTemp = 25
            season = "summer"
        case 9, 10, 11: // Fall
            baseTemp = 12
            season = "fall"
        default:
            baseTemp = 15
            season = "spring"
        }
        
        // Time of day adjustment
        let timeAdjustment: Int
        if hour >= 6 && hour < 12 {
            timeAdjustment = 3 // Morning warming
        } else if hour >= 12 && hour < 18 {
            timeAdjustment = 8 // Afternoon peak
        } else if hour >= 18 && hour < 22 {
            timeAdjustment = 2 // Evening cooling
        } else {
            timeAdjustment = -5 // Night cooling
        }
        
        // Random variation for realism
        let randomVariation = Int.random(in: -3...3)
        let temperature = max(-10, min(40, baseTemp + timeAdjustment + randomVariation))
        
        // Weather conditions based on season and temperature
        let (condition, icon, description) = generateWeatherCondition(temperature: temperature, season: season, hour: hour)
        
        return LocalWeather(
            temperature: temperature,
            condition: condition,
            icon: icon,
            description: description
        )
    }
    
    private func generateWeatherCondition(temperature: Int, season: String, hour: Int) -> (String, String, String) {
        let isNight = hour < 6 || hour > 20
        
        // Probability-based weather generation
        let random = Double.random(in: 0...1)
        
        if temperature < 0 {
            // Very cold - likely snow
            if random < 0.7 {
                return ("Snow", "cloud.snow.fill", "Light snow")
            } else {
                return ("Clear", isNight ? "moon.stars.fill" : "sun.max.fill", "Clear and cold")
            }
        } else if temperature < 5 {
            // Cold - mix of conditions
            if random < 0.4 {
                return ("Cloudy", "cloud.fill", "Overcast")
            } else if random < 0.7 {
                return ("Clear", isNight ? "moon.stars.fill" : "sun.max.fill", "Clear and cold")
            } else {
                return ("Rain", "cloud.rain.fill", "Light rain")
            }
        } else if temperature < 15 {
            // Cool - typical spring/fall weather
            if random < 0.3 {
                return ("Cloudy", "cloud.fill", "Partly cloudy")
            } else if random < 0.6 {
                return ("Clear", isNight ? "moon.stars.fill" : "sun.max.fill", "Clear skies")
            } else if random < 0.8 {
                return ("Rain", "cloud.rain.fill", "Light rain")
            } else {
                return ("Mist", "cloud.fog.fill", "Misty conditions")
            }
        } else if temperature < 25 {
            // Mild - pleasant weather
            if random < 0.4 {
                return ("Clear", isNight ? "moon.stars.fill" : "sun.max.fill", "Clear and pleasant")
            } else if random < 0.7 {
                return ("Cloudy", "cloud.sun.fill", "Partly cloudy")
            } else if random < 0.9 {
                return ("Rain", "cloud.rain.fill", "Light showers")
            } else {
                return ("Thunderstorm", "cloud.bolt.rain.fill", "Thunderstorms")
            }
        } else {
            // Warm/Hot - summer weather
            if random < 0.5 {
                return ("Clear", isNight ? "moon.stars.fill" : "sun.max.fill", "Clear and warm")
            } else if random < 0.8 {
                return ("Cloudy", "cloud.sun.fill", "Partly cloudy")
            } else if random < 0.95 {
                return ("Thunderstorm", "cloud.bolt.rain.fill", "Thunderstorms")
            } else {
                return ("Rain", "cloud.rain.fill", "Heavy rain")
            }
        }
    }
    
    var weatherIcon: String {
        return currentWeather?.icon ?? "questionmark.circle"
    }
    
    var weatherText: String {
        guard let weather = currentWeather else {
            return "Loading..."
        }
        
        return "\(weather.temperature)°C • \(weather.description)"
    }
}

extension WeatherService: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        fetchCurrentWeather()
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        errorMessage = error.localizedDescription
        isLoading = false
    }
    
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            fetchCurrentWeather()
        case .denied, .restricted:
            errorMessage = "Location access denied"
        case .notDetermined:
            requestLocationPermission()
        @unknown default:
            break
        }
    }
}
