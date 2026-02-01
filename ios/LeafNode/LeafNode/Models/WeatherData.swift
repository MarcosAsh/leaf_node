import Foundation

// MARK: - Weather Information

struct WeatherInfo: Identifiable, Codable {
    let id: UUID
    let temperature: Double // Celsius
    let humidity: Double // Percentage
    let conditions: WeatherCondition
    let windSpeed: Double // km/h
    let uvIndex: Double
    let precipitationProbability: Double // Percentage
    let timestamp: Date

    init(
        id: UUID = UUID(),
        temperature: Double,
        humidity: Double,
        conditions: WeatherCondition,
        windSpeed: Double = 0,
        uvIndex: Double = 0,
        precipitationProbability: Double = 0,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.temperature = temperature
        self.humidity = humidity
        self.conditions = conditions
        self.windSpeed = windSpeed
        self.uvIndex = uvIndex
        self.precipitationProbability = precipitationProbability
        self.timestamp = timestamp
    }

    var temperatureFahrenheit: Double {
        (temperature * 9/5) + 32
    }

    var formattedTemperature: String {
        String(format: "%.0f°C", temperature)
    }

    var formattedTemperatureFahrenheit: String {
        String(format: "%.0f°F", temperatureFahrenheit)
    }

    var formattedHumidity: String {
        String(format: "%.0f%%", humidity)
    }
}

// MARK: - Weather Condition

enum WeatherCondition: String, Codable, CaseIterable {
    case clear = "clear"
    case partlyCloudy = "partly_cloudy"
    case cloudy = "cloudy"
    case rain = "rain"
    case heavyRain = "heavy_rain"
    case thunderstorm = "thunderstorm"
    case snow = "snow"
    case fog = "fog"
    case windy = "windy"
    case unknown = "unknown"

    var displayName: String {
        switch self {
        case .clear: return "Clear"
        case .partlyCloudy: return "Partly Cloudy"
        case .cloudy: return "Cloudy"
        case .rain: return "Rain"
        case .heavyRain: return "Heavy Rain"
        case .thunderstorm: return "Thunderstorm"
        case .snow: return "Snow"
        case .fog: return "Fog"
        case .windy: return "Windy"
        case .unknown: return "Unknown"
        }
    }

    var systemIconName: String {
        switch self {
        case .clear: return "sun.max.fill"
        case .partlyCloudy: return "cloud.sun.fill"
        case .cloudy: return "cloud.fill"
        case .rain: return "cloud.rain.fill"
        case .heavyRain: return "cloud.heavyrain.fill"
        case .thunderstorm: return "cloud.bolt.rain.fill"
        case .snow: return "cloud.snow.fill"
        case .fog: return "cloud.fog.fill"
        case .windy: return "wind"
        case .unknown: return "questionmark.circle"
        }
    }
}

// MARK: - Daily Forecast

struct DailyForecast: Identifiable, Codable {
    let id: UUID
    let date: Date
    let highTemperature: Double
    let lowTemperature: Double
    let conditions: WeatherCondition
    let precipitationProbability: Double
    let humidity: Double
    let uvIndex: Double
    let sunrise: Date?
    let sunset: Date?

    init(
        id: UUID = UUID(),
        date: Date,
        highTemperature: Double,
        lowTemperature: Double,
        conditions: WeatherCondition,
        precipitationProbability: Double = 0,
        humidity: Double = 0,
        uvIndex: Double = 0,
        sunrise: Date? = nil,
        sunset: Date? = nil
    ) {
        self.id = id
        self.date = date
        self.highTemperature = highTemperature
        self.lowTemperature = lowTemperature
        self.conditions = conditions
        self.precipitationProbability = precipitationProbability
        self.humidity = humidity
        self.uvIndex = uvIndex
        self.sunrise = sunrise
        self.sunset = sunset
    }

    var dayName: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE"
            return formatter.string(from: date)
        }
    }

    var shortDayName: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEE"
            return formatter.string(from: date)
        }
    }
}

// MARK: - Care Adjustment

struct CareAdjustment: Identifiable, Equatable {
    let id: UUID
    let type: CareAdjustmentType
    let message: String
    let severity: CareAdjustmentSeverity
    let recommendation: String
    let affectedPlantTypes: [String]?

    init(
        id: UUID = UUID(),
        type: CareAdjustmentType,
        message: String,
        severity: CareAdjustmentSeverity,
        recommendation: String,
        affectedPlantTypes: [String]? = nil
    ) {
        self.id = id
        self.type = type
        self.message = message
        self.severity = severity
        self.recommendation = recommendation
        self.affectedPlantTypes = affectedPlantTypes
    }

    static func == (lhs: CareAdjustment, rhs: CareAdjustment) -> Bool {
        lhs.id == rhs.id
    }
}

enum CareAdjustmentType: String, Codable {
    case frostWarning = "frost_warning"
    case heatAdvisory = "heat_advisory"
    case rainAdjustment = "rain_adjustment"
    case droughtWarning = "drought_warning"
    case highWind = "high_wind"
    case lowHumidity = "low_humidity"
    case highHumidity = "high_humidity"
    case uvWarning = "uv_warning"
    case generalTip = "general_tip"

    var displayName: String {
        switch self {
        case .frostWarning: return "Frost Warning"
        case .heatAdvisory: return "Heat Advisory"
        case .rainAdjustment: return "Rain Adjustment"
        case .droughtWarning: return "Drought Warning"
        case .highWind: return "High Wind"
        case .lowHumidity: return "Low Humidity"
        case .highHumidity: return "High Humidity"
        case .uvWarning: return "UV Warning"
        case .generalTip: return "Care Tip"
        }
    }

    var iconName: String {
        switch self {
        case .frostWarning: return "snowflake"
        case .heatAdvisory: return "thermometer.sun.fill"
        case .rainAdjustment: return "cloud.rain.fill"
        case .droughtWarning: return "drop.triangle.fill"
        case .highWind: return "wind"
        case .lowHumidity: return "humidity.fill"
        case .highHumidity: return "humidity.fill"
        case .uvWarning: return "sun.max.trianglebadge.exclamationmark"
        case .generalTip: return "lightbulb.fill"
        }
    }
}

enum CareAdjustmentSeverity: String, Codable, Comparable {
    case low = "low"
    case medium = "medium"
    case high = "high"
    case critical = "critical"

    var displayName: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        case .critical: return "Critical"
        }
    }

    private var sortOrder: Int {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        case .critical: return 3
        }
    }

    static func < (lhs: CareAdjustmentSeverity, rhs: CareAdjustmentSeverity) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

// MARK: - Weather Data Container

struct WeatherData {
    let currentWeather: WeatherInfo
    let forecast: [DailyForecast]
    let careAdjustments: [CareAdjustment]
    let locationName: String?
    let lastUpdated: Date

    init(
        currentWeather: WeatherInfo,
        forecast: [DailyForecast] = [],
        careAdjustments: [CareAdjustment] = [],
        locationName: String? = nil,
        lastUpdated: Date = Date()
    ) {
        self.currentWeather = currentWeather
        self.forecast = forecast
        self.careAdjustments = careAdjustments
        self.locationName = locationName
        self.lastUpdated = lastUpdated
    }

    var sortedAlerts: [CareAdjustment] {
        careAdjustments.sorted { $0.severity > $1.severity }
    }

    var criticalAlerts: [CareAdjustment] {
        careAdjustments.filter { $0.severity == .critical }
    }

    var hasAlerts: Bool {
        !careAdjustments.isEmpty
    }
}
