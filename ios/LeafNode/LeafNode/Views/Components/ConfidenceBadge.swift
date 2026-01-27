import SwiftUI

struct ConfidenceBadge: View {
    let confidence: Float

    var confidenceColor: Color {
        if confidence > 0.8 { return .green }
        if confidence > 0.5 { return .orange }
        return .red
    }

    var confidenceLabel: String {
        if confidence > 0.8 { return "High confidence" }
        if confidence > 0.5 { return "Moderate confidence" }
        return "Low confidence"
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "chart.bar.fill")
                .font(.caption2)
            Text("\(Int(confidence * 100))% - \(confidenceLabel)")
                .font(.caption)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(confidenceColor.opacity(0.15))
        .foregroundStyle(confidenceColor)
        .clipShape(Capsule())
    }
}
