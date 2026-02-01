import SwiftUI

struct WeatherBannerView: View {
    @ObservedObject var weatherService: WeatherService
    @State private var isExpanded = false

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        VStack(spacing: 0) {
            // Main banner
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    isExpanded.toggle()
                }
            } label: {
                mainBannerContent
            }
            .buttonStyle(.plain)

            // Expanded content
            if isExpanded {
                expandedContent
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(alertBorderColor.opacity(0.5), lineWidth: hasAlerts ? 2 : 0)
        )
    }

    // MARK: - Main Banner Content

    private var mainBannerContent: some View {
        HStack(spacing: 12) {
            // Weather icon
            if let weather = weatherService.currentWeather {
                weatherIcon(for: weather.conditions)
                    .font(.system(size: 32))
                    .foregroundStyle(iconGradient(for: weather.conditions))
            } else if weatherService.isLoading {
                ProgressView()
                    .frame(width: 32, height: 32)
            } else {
                Image(systemName: "cloud.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.secondary)
            }

            // Weather info
            VStack(alignment: .leading, spacing: 2) {
                if let weather = weatherService.currentWeather {
                    HStack(spacing: 8) {
                        Text(weather.formattedTemperature)
                            .font(.title2)
                            .fontWeight(.semibold)

                        Text(weather.conditions.displayName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if let location = weatherService.locationName {
                        Text(location)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                } else if weatherService.isLoading {
                    Text("Loading weather...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if let error = weatherService.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(1)
                } else {
                    Text("Tap to load weather")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Alert indicator or expand chevron
            if hasAlerts {
                alertIndicator
            }

            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.leading, 4)
        }
        .padding()
    }

    // MARK: - Expanded Content

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
                .padding(.horizontal)

            // Weather details
            if let weather = weatherService.currentWeather {
                HStack(spacing: 16) {
                    weatherDetailItem(
                        icon: "humidity.fill",
                        value: weather.formattedHumidity,
                        label: "Humidity"
                    )

                    weatherDetailItem(
                        icon: "wind",
                        value: "\(Int(weather.windSpeed)) km/h",
                        label: "Wind"
                    )

                    weatherDetailItem(
                        icon: "sun.max.fill",
                        value: String(format: "%.0f", weather.uvIndex),
                        label: "UV Index"
                    )
                }
                .padding(.horizontal)
            }

            // Care alerts
            if !weatherService.careAdjustments.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Plant Care Alerts")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)

                    ForEach(weatherService.careAdjustments.prefix(3)) { adjustment in
                        alertRow(adjustment)
                    }
                }
            }

            // Mini forecast
            if !weatherService.forecast.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Upcoming")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(weatherService.forecast.prefix(5)) { day in
                                miniForecastItem(day)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }

            // Refresh button
            HStack {
                Spacer()
                Button {
                    Task {
                        await weatherService.forceRefresh()
                    }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.caption)
                        .foregroundStyle(leafGreen)
                }
                .disabled(weatherService.isLoading)
            }
            .padding(.horizontal)
            .padding(.bottom, 12)
        }
    }

    // MARK: - Components

    private func weatherIcon(for condition: WeatherCondition) -> some View {
        Image(systemName: condition.systemIconName)
    }

    private func iconGradient(for condition: WeatherCondition) -> LinearGradient {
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

    private func weatherDetailItem(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)

            Text(label)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private func alertRow(_ adjustment: CareAdjustment) -> some View {
        HStack(spacing: 10) {
            Image(systemName: adjustment.type.iconName)
                .font(.subheadline)
                .foregroundStyle(severityColor(adjustment.severity))
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(adjustment.message)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(adjustment.recommendation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(severityColor(adjustment.severity).opacity(0.08))
    }

    private func miniForecastItem(_ day: DailyForecast) -> some View {
        VStack(spacing: 6) {
            Text(day.shortDayName)
                .font(.caption)
                .foregroundStyle(.secondary)

            Image(systemName: day.conditions.systemIconName)
                .font(.title3)
                .foregroundStyle(iconGradient(for: day.conditions))

            HStack(spacing: 4) {
                Text("\(Int(day.highTemperature))°")
                    .font(.caption)
                    .fontWeight(.medium)

                Text("\(Int(day.lowTemperature))°")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 56)
        .padding(.vertical, 8)
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var alertIndicator: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(alertBorderColor)
                .frame(width: 8, height: 8)

            Text("\(weatherService.careAdjustments.count)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(alertBorderColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(alertBorderColor.opacity(0.15))
        .clipShape(Capsule())
    }

    // MARK: - Helpers

    private var hasAlerts: Bool {
        !weatherService.careAdjustments.isEmpty
    }

    private var alertBorderColor: Color {
        guard let highestSeverity = weatherService.careAdjustments.map({ $0.severity }).max() else {
            return .clear
        }
        return severityColor(highestSeverity)
    }

    private func severityColor(_ severity: CareAdjustmentSeverity) -> Color {
        switch severity {
        case .low:
            return leafGreen
        case .medium:
            return .orange
        case .high:
            return .red
        case .critical:
            return .purple
        }
    }
}

// MARK: - Compact Weather Banner

struct CompactWeatherBanner: View {
    @ObservedObject var weatherService: WeatherService
    var onTap: (() -> Void)?

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        Button {
            onTap?()
        } label: {
            HStack(spacing: 8) {
                if let weather = weatherService.currentWeather {
                    Image(systemName: weather.conditions.systemIconName)
                        .font(.subheadline)
                        .foregroundStyle(leafGreen)

                    Text(weather.formattedTemperature)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    if !weatherService.careAdjustments.isEmpty {
                        Circle()
                            .fill(.orange)
                            .frame(width: 6, height: 6)
                    }
                } else if weatherService.isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                } else {
                    Image(systemName: "cloud.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        WeatherBannerView(weatherService: WeatherService())
            .padding()

        CompactWeatherBanner(weatherService: WeatherService())
    }
}
