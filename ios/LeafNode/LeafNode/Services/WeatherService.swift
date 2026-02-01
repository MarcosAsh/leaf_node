import Foundation
import CoreLocation
import Combine

// MARK: - Weather Service

@MainActor
class WeatherService: NSObject, ObservableObject {
    // MARK: - Published Properties

    @Published var currentWeather: WeatherInfo?
    @Published var forecast: [DailyForecast] = []
    @Published var careAdjustments: [CareAdjustment] = []
    @Published var locationName: String?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var locationAuthorized = false
    @Published var isOffline = false
    @Published var lastUpdated: Date?

    // MARK: - Private Properties

    private let locationManager = CLLocationManager()
    private var currentLocation: CLLocation?
    private let cacheExpirationMinutes: Double = 60 // Cache valid for 1 hour
    private let offlineCacheExpirationHours: Double = 24 // Offline cache valid for 24 hours
    private var geocoder = CLGeocoder()

    // Cache keys
    private let cacheKey = "weather_cache"
    private let cacheTimeKey = "weather_cache_time"
    private let locationNameKey = "weather_location_name"

    // MARK: - Initialization

    override init() {
        super.init()
        setupLocationManager()
        loadCachedWeather()
    }

    // MARK: - Location Setup

    private func setupLocationManager() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestLocationPermission() {
        let status = locationManager.authorizationStatus
        switch status {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationAuthorized = true
            locationManager.requestLocation()
        case .denied, .restricted:
            locationAuthorized = false
            errorMessage = "Location access denied. Please enable in Settings."
        @unknown default:
            break
        }
    }

    // MARK: - Cache Management

    private func loadCachedWeather() {
        guard let cacheData = UserDefaults.standard.data(forKey: cacheKey),
              let cacheTime = UserDefaults.standard.object(forKey: cacheTimeKey) as? Date else {
            return
        }

        // Check if cache is still valid (24 hours for offline)
        let hoursSinceCache = Date().timeIntervalSince(cacheTime) / 3600
        guard hoursSinceCache < offlineCacheExpirationHours else {
            clearCache()
            return
        }

        do {
            let cached = try JSONDecoder().decode(WeatherCache.self, from: cacheData)
            self.currentWeather = cached.currentWeather
            self.forecast = cached.forecast
            self.careAdjustments = generateCareAdjustments(
                current: cached.currentWeather,
                forecast: cached.forecast
            )
            self.lastUpdated = cacheTime
            self.locationName = UserDefaults.standard.string(forKey: locationNameKey)
            self.isOffline = true

            print("Loaded cached weather from \(cacheTime)")
        } catch {
            print("Failed to load cached weather: \(error)")
            clearCache()
        }
    }

    private func saveWeatherToCache() {
        guard let weather = currentWeather else { return }

        let cache = WeatherCache(
            currentWeather: weather,
            forecast: forecast
        )

        do {
            let data = try JSONEncoder().encode(cache)
            UserDefaults.standard.set(data, forKey: cacheKey)
            UserDefaults.standard.set(Date(), forKey: cacheTimeKey)
            if let name = locationName {
                UserDefaults.standard.set(name, forKey: locationNameKey)
            }
            print("Saved weather to cache")
        } catch {
            print("Failed to save weather cache: \(error)")
        }
    }

    private func clearCache() {
        UserDefaults.standard.removeObject(forKey: cacheKey)
        UserDefaults.standard.removeObject(forKey: cacheTimeKey)
        UserDefaults.standard.removeObject(forKey: locationNameKey)
    }

    private func isCacheValid() -> Bool {
        guard let cacheTime = UserDefaults.standard.object(forKey: cacheTimeKey) as? Date else {
            return false
        }
        let minutesSinceCache = Date().timeIntervalSince(cacheTime) / 60
        return minutesSinceCache < cacheExpirationMinutes
    }

    // MARK: - Weather Fetching

    func refreshWeather() async {
        guard let location = currentLocation else {
            requestLocationPermission()
            return
        }

        // Check cache first (skip fetch if recent)
        if isCacheValid() && currentWeather != nil {
            isOffline = false
            return
        }

        await fetchWeather(for: location)
    }

    func forceRefresh() async {
        guard let location = currentLocation else {
            requestLocationPermission()
            return
        }
        await fetchWeather(for: location)
    }

    private func fetchWeather(for location: CLLocation) async {
        isLoading = true
        errorMessage = nil

        do {
            // Fetch from Open-Meteo API (free, no API key required)
            let weatherData = try await fetchFromOpenMeteo(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            )

            currentWeather = weatherData.currentWeather
            forecast = weatherData.forecast
            careAdjustments = generateCareAdjustments(
                current: weatherData.currentWeather,
                forecast: weatherData.forecast
            )
            lastUpdated = Date()
            isOffline = false

            // Save to cache
            saveWeatherToCache()

            // Get location name
            await reverseGeocode(location: location)

        } catch {
            // If fetch fails but we have cache, use it
            if currentWeather != nil {
                isOffline = true
                errorMessage = nil // Don't show error if we have cached data
            } else {
                errorMessage = "Unable to fetch weather. Check your connection."
            }
            print("Weather fetch error: \(error)")
        }

        isLoading = false
    }

    // MARK: - Open-Meteo API

    private func fetchFromOpenMeteo(latitude: Double, longitude: Double) async throws -> (currentWeather: WeatherInfo, forecast: [DailyForecast]) {
        let urlString = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,uv_index&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,relative_humidity_2m_mean,uv_index_max,sunrise,sunset&timezone=auto&forecast_days=7"

        guard let url = URL(string: urlString) else {
            throw WeatherError.invalidURL
        }

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw WeatherError.invalidResponse
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let apiResponse = try decoder.decode(OpenMeteoResponse.self, from: data)

        return parseOpenMeteoResponse(apiResponse)
    }

    private func parseOpenMeteoResponse(_ response: OpenMeteoResponse) -> (currentWeather: WeatherInfo, forecast: [DailyForecast]) {
        // Parse current weather
        let currentCondition = weatherCodeToCondition(response.current.weatherCode)
        let current = WeatherInfo(
            temperature: response.current.temperature,
            humidity: response.current.humidity,
            conditions: currentCondition,
            windSpeed: response.current.windSpeed,
            uvIndex: response.current.uvIndex ?? 0,
            precipitationProbability: 0,
            timestamp: Date()
        )

        // Parse daily forecast
        var dailyForecast: [DailyForecast] = []
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let timeFormatter = ISO8601DateFormatter()
        timeFormatter.formatOptions = [.withFullDate, .withTime, .withDashSeparatorInDate, .withColonSeparatorInTime]

        for i in 0..<min(response.daily.time.count, 7) {
            let dateString = response.daily.time[i]
            guard let date = dateFormatter.date(from: dateString) else { continue }

            let sunrise: Date? = {
                if i < response.daily.sunrise.count {
                    return timeFormatter.date(from: response.daily.sunrise[i])
                }
                return nil
            }()

            let sunset: Date? = {
                if i < response.daily.sunset.count {
                    return timeFormatter.date(from: response.daily.sunset[i])
                }
                return nil
            }()

            let forecast = DailyForecast(
                date: date,
                highTemperature: response.daily.temperatureMax[i],
                lowTemperature: response.daily.temperatureMin[i],
                conditions: weatherCodeToCondition(response.daily.weatherCode[i]),
                precipitationProbability: response.daily.precipitationProbabilityMax[i],
                humidity: response.daily.humidityMean[i],
                uvIndex: response.daily.uvIndexMax[i],
                sunrise: sunrise,
                sunset: sunset
            )
            dailyForecast.append(forecast)
        }

        return (current, dailyForecast)
    }

    private func weatherCodeToCondition(_ code: Int) -> WeatherCondition {
        // WMO Weather interpretation codes
        // https://open-meteo.com/en/docs
        switch code {
        case 0:
            return .clear
        case 1, 2:
            return .partlyCloudy
        case 3:
            return .cloudy
        case 45, 48:
            return .fog
        case 51, 53, 55, 56, 57, 61, 63, 80:
            return .rain
        case 65, 66, 67, 81, 82:
            return .heavyRain
        case 71, 73, 75, 77, 85, 86:
            return .snow
        case 95, 96, 99:
            return .thunderstorm
        default:
            return .unknown
        }
    }

    // MARK: - Care Adjustments

    private func generateCareAdjustments(current: WeatherInfo, forecast: [DailyForecast]) -> [CareAdjustment] {
        var adjustments: [CareAdjustment] = []

        // Check for frost warning
        if current.temperature <= 4 {
            adjustments.append(CareAdjustment(
                type: .frostWarning,
                message: "Frost conditions detected",
                severity: current.temperature <= 0 ? .critical : .high,
                recommendation: "Move sensitive plants indoors or cover outdoor plants with frost cloth. Avoid watering in the evening.",
                affectedPlantTypes: ["Tropical plants", "Succulents", "Annual flowers"]
            ))
        }

        // Check forecast for upcoming frost
        for day in forecast.prefix(3) {
            if day.lowTemperature <= 2 {
                let dayName = day.dayName.lowercased()
                adjustments.append(CareAdjustment(
                    type: .frostWarning,
                    message: "Frost expected \(dayName)",
                    severity: day.lowTemperature <= 0 ? .high : .medium,
                    recommendation: "Prepare frost protection for \(dayName). Low of \(String(format: "%.0f", day.lowTemperature))°C expected."
                ))
                break // Only show one forecast warning
            }
        }

        // Heat advisory
        if current.temperature >= 32 {
            adjustments.append(CareAdjustment(
                type: .heatAdvisory,
                message: "Extreme heat conditions",
                severity: current.temperature >= 38 ? .critical : .high,
                recommendation: "Water plants early morning or evening. Provide shade for heat-sensitive plants. Increase watering frequency.",
                affectedPlantTypes: ["Leafy greens", "Hydrangeas", "Impatiens"]
            ))
        } else if current.temperature >= 28 {
            adjustments.append(CareAdjustment(
                type: .heatAdvisory,
                message: "Hot weather advisory",
                severity: .medium,
                recommendation: "Monitor soil moisture more frequently. Consider mulching to retain moisture."
            ))
        }

        // Rain adjustment
        if current.conditions == .rain || current.conditions == .heavyRain {
            adjustments.append(CareAdjustment(
                type: .rainAdjustment,
                message: "Rain detected - skip watering",
                severity: .low,
                recommendation: "Natural rainfall is watering your plants. Check drainage to prevent waterlogging."
            ))
        } else if let tomorrow = forecast.first, tomorrow.precipitationProbability > 70 {
            adjustments.append(CareAdjustment(
                type: .rainAdjustment,
                message: "Rain expected tomorrow",
                severity: .low,
                recommendation: "Consider reducing today's watering as rain is forecasted."
            ))
        }

        // Drought warning - no rain expected and low humidity
        let upcomingRainDays = forecast.prefix(5).filter { $0.precipitationProbability > 30 }.count
        if upcomingRainDays == 0 && current.humidity < 40 {
            adjustments.append(CareAdjustment(
                type: .droughtWarning,
                message: "Dry conditions expected",
                severity: .medium,
                recommendation: "No rain in forecast. Increase watering and consider deep watering techniques."
            ))
        }

        // High wind
        if current.windSpeed > 40 {
            adjustments.append(CareAdjustment(
                type: .highWind,
                message: "High wind conditions",
                severity: current.windSpeed > 60 ? .high : .medium,
                recommendation: "Stake tall plants and move potted plants to sheltered areas. Avoid spraying pesticides."
            ))
        }

        // Humidity issues
        if current.humidity > 85 {
            adjustments.append(CareAdjustment(
                type: .highHumidity,
                message: "High humidity - fungal risk",
                severity: .medium,
                recommendation: "Monitor for fungal diseases. Improve air circulation around plants. Avoid overhead watering."
            ))
        } else if current.humidity < 30 {
            adjustments.append(CareAdjustment(
                type: .lowHumidity,
                message: "Low humidity conditions",
                severity: .medium,
                recommendation: "Mist humidity-loving plants or use a humidity tray. Indoor plants may need extra attention."
            ))
        }

        // UV warning
        if current.uvIndex >= 8 {
            adjustments.append(CareAdjustment(
                type: .uvWarning,
                message: "Very high UV index",
                severity: current.uvIndex >= 11 ? .high : .medium,
                recommendation: "Provide shade for sensitive plants during peak hours. Recently transplanted seedlings are especially vulnerable."
            ))
        }

        return adjustments
    }

    // MARK: - Geocoding

    private func reverseGeocode(location: CLLocation) async {
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                locationName = placemark.locality ?? placemark.administrativeArea ?? "Unknown Location"
                // Save location name to cache
                if let name = locationName {
                    UserDefaults.standard.set(name, forKey: locationNameKey)
                }
            }
        } catch {
            locationName = nil
        }
    }

    // MARK: - Weather Data Convenience

    var weatherData: WeatherData? {
        guard let current = currentWeather else { return nil }
        return WeatherData(
            currentWeather: current,
            forecast: forecast,
            careAdjustments: careAdjustments,
            locationName: locationName,
            lastUpdated: lastUpdated ?? Date()
        )
    }
}

// MARK: - CLLocationManagerDelegate

extension WeatherService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }

        Task { @MainActor in
            self.currentLocation = location
            await self.fetchWeather(for: location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            // Don't show error if we have cached data
            if self.currentWeather == nil {
                self.errorMessage = "Location error: \(error.localizedDescription)"
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                self.locationAuthorized = true
                manager.requestLocation()
            case .denied, .restricted:
                self.locationAuthorized = false
                // Only show error if we don't have cached data
                if self.currentWeather == nil {
                    self.errorMessage = "Location access denied. Please enable in Settings."
                }
            case .notDetermined:
                self.locationAuthorized = false
            @unknown default:
                break
            }
        }
    }
}

// MARK: - Weather Cache Model

private struct WeatherCache: Codable {
    let currentWeather: WeatherInfo
    let forecast: [DailyForecast]
}

// MARK: - Weather Errors

enum WeatherError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case decodingError
    case locationNotAvailable

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid weather service URL"
        case .invalidResponse:
            return "Invalid response from weather service"
        case .decodingError:
            return "Failed to parse weather data"
        case .locationNotAvailable:
            return "Location not available"
        }
    }
}

// MARK: - Open-Meteo API Response Models

private struct OpenMeteoResponse: Codable {
    let current: CurrentWeather
    let daily: DailyWeather

    struct CurrentWeather: Codable {
        let temperature: Double
        let humidity: Double
        let weatherCode: Int
        let windSpeed: Double
        let uvIndex: Double?

        enum CodingKeys: String, CodingKey {
            case temperature = "temperature_2m"
            case humidity = "relative_humidity_2m"
            case weatherCode = "weather_code"
            case windSpeed = "wind_speed_10m"
            case uvIndex = "uv_index"
        }
    }

    struct DailyWeather: Codable {
        let time: [String]
        let weatherCode: [Int]
        let temperatureMax: [Double]
        let temperatureMin: [Double]
        let precipitationProbabilityMax: [Double]
        let humidityMean: [Double]
        let uvIndexMax: [Double]
        let sunrise: [String]
        let sunset: [String]

        enum CodingKeys: String, CodingKey {
            case time
            case weatherCode = "weather_code"
            case temperatureMax = "temperature_2m_max"
            case temperatureMin = "temperature_2m_min"
            case precipitationProbabilityMax = "precipitation_probability_max"
            case humidityMean = "relative_humidity_2m_mean"
            case uvIndexMax = "uv_index_max"
            case sunrise
            case sunset
        }
    }
}
