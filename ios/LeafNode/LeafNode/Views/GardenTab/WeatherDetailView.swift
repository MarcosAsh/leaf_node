import SwiftUI

struct WeatherDetailView: View {
    @StateObject private var weatherService = WeatherService()
    @Environment(\.dismiss) private var dismiss

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Current conditions card
                    currentConditionsCard

                    // Care alerts section
                    if !weatherService.careAdjustments.isEmpty {
                        careAlertsSection
                    }

                    // 5-day forecast
                    forecastSection

                    // Plant care tips by day
                    dailyCareSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Weather & Care")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            await weatherService.forceRefresh()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(weatherService.isLoading)
                }
            }
            .refreshable {
                await weatherService.forceRefresh()
            }
        }
        .task {
            await weatherService.refreshWeather()
        }
    }

    // MARK: - Current Conditions Card

    private var currentConditionsCard: some View {
        VStack(spacing: 16) {
            if let weather = weatherService.currentWeather {
                // Location and time
                HStack {
                    if let location = weatherService.locationName {
                        Label(location, systemImage: "location.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if weatherService.isOffline {
                        Label("Offline", systemImage: "icloud.slash")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.orange.opacity(0.15))
                            .clipShape(Capsule())
                    }

                    if let lastUpdated = weatherService.lastUpdated {
                        Text("Updated \(formattedTime(lastUpdated))")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }

                // Main weather display
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(weather.formattedTemperature)
                            .font(.system(size: 64, weight: .thin))

                        Text(weather.conditions.displayName)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: weather.conditions.systemIconName)
                        .font(.system(size: 72))
                        .foregroundStyle(weatherIconGradient(weather.conditions))
                        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
                }

                Divider()

                // Weather details grid
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 16) {
                    weatherDetailCell(
                        icon: "humidity.fill",
                        value: weather.formattedHumidity,
                        label: "Humidity",
                        color: .blue
                    )

                    weatherDetailCell(
                        icon: "wind",
                        value: "\(Int(weather.windSpeed)) km/h",
                        label: "Wind",
                        color: .teal
                    )

                    weatherDetailCell(
                        icon: "sun.max.fill",
                        value: uvIndexLabel(weather.uvIndex),
                        label: "UV Index",
                        color: uvIndexColor(weather.uvIndex)
                    )
                }
            } else if weatherService.isLoading {
                loadingView
            } else if let error = weatherService.errorMessage {
                errorView(error)
            } else {
                noDataView
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 4)
    }

    // MARK: - Care Alerts Section

    private var careAlertsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Plant Care Alerts", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.primary)

            ForEach(weatherService.careAdjustments.sorted { $0.severity > $1.severity }) { adjustment in
                CareAlertCard(adjustment: adjustment)
            }
        }
    }

    // MARK: - Forecast Section

    private var forecastSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("5-Day Forecast", systemImage: "calendar")
                .font(.headline)

            VStack(spacing: 0) {
                ForEach(Array(weatherService.forecast.prefix(5).enumerated()), id: \.element.id) { index, day in
                    ForecastRow(day: day)

                    if index < min(weatherService.forecast.count, 5) - 1 {
                        Divider()
                            .padding(.leading, 50)
                    }
                }
            }
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - Daily Care Section

    private var dailyCareSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Daily Care Guide", systemImage: "leaf.fill")
                .font(.headline)
                .foregroundStyle(leafGreen)

            ForEach(weatherService.forecast.prefix(5)) { day in
                DailyCareCard(day: day, careRecommendations: generateDailyCare(for: day))
            }
        }
    }

    // MARK: - Components

    private func weatherDetailCell(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)

            Text(value)
                .font(.headline)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)

            Text("Loading weather data...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.icloud.fill")
                .font(.largeTitle)
                .foregroundStyle(.red.opacity(0.7))

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Retry") {
                Task {
                    await weatherService.forceRefresh()
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(leafGreen)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    private var noDataView: some View {
        VStack(spacing: 12) {
            Image(systemName: "location.slash.fill")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text("Weather data unavailable")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button("Enable Location") {
                weatherService.requestLocationPermission()
            }
            .buttonStyle(.borderedProminent)
            .tint(leafGreen)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    // MARK: - Helpers

    private func formattedTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func weatherIconGradient(_ condition: WeatherCondition) -> LinearGradient {
        switch condition {
        case .clear:
            return LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom)
        case .partlyCloudy:
            return LinearGradient(colors: [.yellow, .gray], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .cloudy:
            return LinearGradient(colors: [.gray, .gray.opacity(0.7)], startPoint: .top, endPoint: .bottom)
        case .rain, .heavyRain:
            return LinearGradient(colors: [.blue, .cyan], startPoint: .top, endPoint: .bottom)
        case .thunderstorm:
            return LinearGradient(colors: [.purple, .blue], startPoint: .top, endPoint: .bottom)
        case .snow:
            return LinearGradient(colors: [.white, .cyan], startPoint: .top, endPoint: .bottom)
        case .fog:
            return LinearGradient(colors: [.gray.opacity(0.6), .gray.opacity(0.3)], startPoint: .top, endPoint: .bottom)
        case .windy:
            return LinearGradient(colors: [.teal, .mint], startPoint: .leading, endPoint: .trailing)
        case .unknown:
            return LinearGradient(colors: [.gray, .gray], startPoint: .top, endPoint: .bottom)
        }
    }

    private func uvIndexLabel(_ index: Double) -> String {
        switch index {
        case 0..<3: return "Low"
        case 3..<6: return "Moderate"
        case 6..<8: return "High"
        case 8..<11: return "Very High"
        default: return "Extreme"
        }
    }

    private func uvIndexColor(_ index: Double) -> Color {
        switch index {
        case 0..<3: return .green
        case 3..<6: return .yellow
        case 6..<8: return .orange
        case 8..<11: return .red
        default: return .purple
        }
    }

    private func generateDailyCare(for day: DailyForecast) -> [String] {
        var recommendations: [String] = []

        // Temperature-based recommendations
        if day.lowTemperature <= 4 {
            recommendations.append("Protect frost-sensitive plants overnight")
        }
        if day.highTemperature >= 32 {
            recommendations.append("Water early morning to avoid evaporation")
        }

        // Rain-based recommendations
        if day.precipitationProbability > 70 {
            recommendations.append("Skip watering - rain expected")
        } else if day.precipitationProbability < 20 && day.highTemperature > 25 {
            recommendations.append("Check soil moisture and water if needed")
        }

        // Humidity recommendations
        if day.humidity > 85 {
            recommendations.append("Watch for fungal disease signs")
        } else if day.humidity < 30 {
            recommendations.append("Mist humidity-loving plants")
        }

        // UV recommendations
        if day.uvIndex >= 8 {
            recommendations.append("Provide afternoon shade for delicate plants")
        }

        // Default if no specific recommendations
        if recommendations.isEmpty {
            recommendations.append("Ideal conditions for most plants")
        }

        return recommendations
    }
}

// MARK: - Care Alert Card

struct CareAlertCard: View {
    let adjustment: CareAdjustment

    private var severityColor: Color {
        switch adjustment.severity {
        case .low: return Color(red: 0.2, green: 0.65, blue: 0.4)
        case .medium: return .orange
        case .high: return .red
        case .critical: return .purple
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(severityColor.opacity(0.15))
                    .frame(width: 40, height: 40)

                Image(systemName: adjustment.type.iconName)
                    .font(.system(size: 18))
                    .foregroundStyle(severityColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(adjustment.message)
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Spacer()

                    Text(adjustment.severity.displayName)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(severityColor)
                        .clipShape(Capsule())
                }

                Text(adjustment.recommendation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let plants = adjustment.affectedPlantTypes, !plants.isEmpty {
                    Text("Affected: \(plants.joined(separator: ", "))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 2)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(severityColor.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - Forecast Row

struct ForecastRow: View {
    let day: DailyForecast

    var body: some View {
        HStack(spacing: 16) {
            Text(day.dayName)
                .font(.subheadline)
                .frame(width: 80, alignment: .leading)

            Image(systemName: day.conditions.systemIconName)
                .font(.title3)
                .foregroundStyle(conditionColor)
                .frame(width: 30)

            Spacer()

            // Precipitation probability
            if day.precipitationProbability > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "drop.fill")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                    Text("\(Int(day.precipitationProbability))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(width: 45)
            } else {
                Spacer()
                    .frame(width: 45)
            }

            // Temperature range
            HStack(spacing: 8) {
                Text("\(Int(day.lowTemperature))°")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .trailing)

                temperatureBar

                Text("\(Int(day.highTemperature))°")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .frame(width: 30, alignment: .leading)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    private var conditionColor: Color {
        switch day.conditions {
        case .clear: return .yellow
        case .partlyCloudy: return .orange
        case .cloudy: return .gray
        case .rain, .heavyRain: return .blue
        case .thunderstorm: return .purple
        case .snow: return .cyan
        case .fog: return .gray.opacity(0.6)
        case .windy: return .teal
        case .unknown: return .gray
        }
    }

    private var temperatureBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 4)

                Capsule()
                    .fill(temperatureGradient)
                    .frame(width: barWidth(in: geometry.size.width), height: 4)
                    .offset(x: barOffset(in: geometry.size.width))
            }
        }
        .frame(width: 60, height: 4)
    }

    private var temperatureGradient: LinearGradient {
        LinearGradient(
            colors: [.blue, .green, .yellow, .orange, .red],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private func barWidth(in totalWidth: CGFloat) -> CGFloat {
        let range = day.highTemperature - day.lowTemperature
        let normalizedRange = min(range / 30, 1.0) // Assume 30 degree max range
        return max(totalWidth * normalizedRange, 10)
    }

    private func barOffset(in totalWidth: CGFloat) -> CGFloat {
        let normalizedLow = (day.lowTemperature + 10) / 50 // Assume -10 to 40 range
        return totalWidth * min(max(normalizedLow, 0), 1.0)
    }
}

// MARK: - Daily Care Card

struct DailyCareCard: View {
    let day: DailyForecast
    let careRecommendations: [String]

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(day.dayName)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Spacer()

                HStack(spacing: 8) {
                    Image(systemName: day.conditions.systemIconName)
                        .foregroundStyle(.secondary)

                    Text("\(Int(day.highTemperature))° / \(Int(day.lowTemperature))°")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(careRecommendations, id: \.self) { recommendation in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "leaf.fill")
                        .font(.caption2)
                        .foregroundStyle(leafGreen)
                        .padding(.top, 2)

                    Text(recommendation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Preview

#Preview {
    WeatherDetailView()
}
