import SwiftUI

struct PhotoComparisonView: View {
    let beforePhoto: DatedPhoto
    let afterPhoto: DatedPhoto

    @State private var comparisonMode: ComparisonMode = .sideBySide
    @State private var sliderPosition: CGFloat = 0.5

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    enum ComparisonMode: String, CaseIterable {
        case sideBySide = "Side by Side"
        case slider = "Slider"
    }

    var body: some View {
        VStack(spacing: 20) {
            // Mode selector
            Picker("Comparison Mode", selection: $comparisonMode) {
                ForEach(ComparisonMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            // Comparison view
            switch comparisonMode {
            case .sideBySide:
                sideBySideView
            case .slider:
                sliderView
            }

            Spacer()
        }
        .padding(.top)
    }

    // MARK: - Side by Side View

    private var sideBySideView: some View {
        HStack(spacing: 16) {
            // Before
            photoCard(
                photo: beforePhoto,
                label: "Before",
                sublabel: formatDate(beforePhoto.date)
            )

            // After
            photoCard(
                photo: afterPhoto,
                label: "After",
                sublabel: formatDate(afterPhoto.date)
            )
        }
        .padding(.horizontal)
    }

    private func photoCard(photo: DatedPhoto, label: String, sublabel: String) -> some View {
        VStack(spacing: 8) {
            if let image = photo.photo {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 4)
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.2))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        Image(systemName: "photo")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    }
            }

            VStack(spacing: 2) {
                Text(label)
                    .font(.headline)
                    .foregroundStyle(label == "Before" ? .orange : leafGreen)

                Text(sublabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Slider View

    private var sliderView: some View {
        GeometryReader { geometry in
            ZStack {
                // After image (full)
                if let afterImage = afterPhoto.photo {
                    Image(uiImage: afterImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.width)
                        .clipped()
                }

                // Before image (clipped)
                if let beforeImage = beforePhoto.photo {
                    Image(uiImage: beforeImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.width)
                        .clipped()
                        .mask(
                            HStack(spacing: 0) {
                                Rectangle()
                                    .frame(width: geometry.size.width * sliderPosition)
                                Spacer(minLength: 0)
                            }
                        )
                }

                // Slider line
                sliderLine(in: geometry)

                // Date labels
                dateLabels(in: geometry)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let newPosition = value.location.x / geometry.size.width
                        sliderPosition = min(max(newPosition, 0.05), 0.95)
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(.horizontal)
    }

    private func sliderLine(in geometry: GeometryProxy) -> some View {
        ZStack {
            // Vertical line
            Rectangle()
                .fill(.white)
                .frame(width: 3)
                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 0)

            // Handle
            Circle()
                .fill(.white)
                .frame(width: 44, height: 44)
                .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 0)
                .overlay {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.caption2)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
        }
        .position(x: geometry.size.width * sliderPosition, y: geometry.size.width / 2)
    }

    private func dateLabels(in geometry: GeometryProxy) -> some View {
        VStack {
            Spacer()

            HStack {
                // Before label
                dateBadge(label: "Before", date: beforePhoto.date, alignment: .leading)

                Spacer()

                // After label
                dateBadge(label: "After", date: afterPhoto.date, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }

    private func dateBadge(label: String, date: Date, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(label)
                .font(.caption2)
                .fontWeight(.semibold)

            Text(formatDate(date))
                .font(.caption2)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }

    // MARK: - Helper

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Standalone Photo Comparison View

/// A standalone view that can be used with any two UIImages
struct StandalonePhotoComparisonView: View {
    let beforeImage: UIImage
    let afterImage: UIImage
    let beforeDate: Date
    let afterDate: Date
    let beforeLabel: String
    let afterLabel: String

    @State private var comparisonMode: ComparisonMode = .sideBySide
    @State private var sliderPosition: CGFloat = 0.5

    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    enum ComparisonMode: String, CaseIterable {
        case sideBySide = "Side by Side"
        case slider = "Slider"
    }

    init(
        beforeImage: UIImage,
        afterImage: UIImage,
        beforeDate: Date,
        afterDate: Date,
        beforeLabel: String = "Before",
        afterLabel: String = "After"
    ) {
        self.beforeImage = beforeImage
        self.afterImage = afterImage
        self.beforeDate = beforeDate
        self.afterDate = afterDate
        self.beforeLabel = beforeLabel
        self.afterLabel = afterLabel
    }

    var body: some View {
        VStack(spacing: 20) {
            Picker("Mode", selection: $comparisonMode) {
                ForEach(ComparisonMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            switch comparisonMode {
            case .sideBySide:
                sideBySideContent
            case .slider:
                sliderContent
            }

            Spacer()
        }
        .padding(.top)
    }

    private var sideBySideContent: some View {
        HStack(spacing: 16) {
            VStack(spacing: 8) {
                Image(uiImage: beforeImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 4)

                VStack(spacing: 2) {
                    Text(beforeLabel)
                        .font(.headline)
                        .foregroundStyle(.orange)
                    Text(formatDate(beforeDate))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 8) {
                Image(uiImage: afterImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 4)

                VStack(spacing: 2) {
                    Text(afterLabel)
                        .font(.headline)
                        .foregroundStyle(leafGreen)
                    Text(formatDate(afterDate))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal)
    }

    private var sliderContent: some View {
        GeometryReader { geometry in
            ZStack {
                Image(uiImage: afterImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.width)
                    .clipped()

                Image(uiImage: beforeImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.width)
                    .clipped()
                    .mask(
                        HStack(spacing: 0) {
                            Rectangle()
                                .frame(width: geometry.size.width * sliderPosition)
                            Spacer(minLength: 0)
                        }
                    )

                // Slider handle
                ZStack {
                    Rectangle()
                        .fill(.white)
                        .frame(width: 3)
                        .shadow(color: .black.opacity(0.3), radius: 2)

                    Circle()
                        .fill(.white)
                        .frame(width: 44, height: 44)
                        .shadow(color: .black.opacity(0.3), radius: 4)
                        .overlay {
                            HStack(spacing: 2) {
                                Image(systemName: "chevron.left")
                                    .font(.caption2)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.secondary)
                        }
                }
                .position(x: geometry.size.width * sliderPosition, y: geometry.size.width / 2)

                // Labels
                VStack {
                    Spacer()
                    HStack {
                        labelBadge(beforeLabel, date: beforeDate)
                        Spacer()
                        labelBadge(afterLabel, date: afterDate)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let newPosition = value.location.x / geometry.size.width
                        sliderPosition = min(max(newPosition, 0.05), 0.95)
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(.horizontal)
    }

    private func labelBadge(_ label: String, date: Date) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .fontWeight(.semibold)
            Text(formatDate(date))
                .font(.caption2)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Preview

#Preview("Photo Comparison View") {
    let calendar = Calendar.current
    let now = Date()

    // Create sample dated photos with placeholder data
    let beforePhoto = DatedPhoto(
        date: calendar.date(byAdding: .day, value: -14, to: now)!,
        photoData: Data(),
        caption: "Initial symptoms"
    )

    let afterPhoto = DatedPhoto(
        date: now,
        photoData: Data(),
        caption: "After treatment"
    )

    return NavigationStack {
        PhotoComparisonView(
            beforePhoto: beforePhoto,
            afterPhoto: afterPhoto
        )
        .navigationTitle("Progress Comparison")
        .navigationBarTitleDisplayMode(.inline)
    }
}
