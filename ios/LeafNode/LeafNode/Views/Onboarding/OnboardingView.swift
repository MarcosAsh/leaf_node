import SwiftUI

struct OnboardingView: View {
    @Binding var hasCompletedOnboarding: Bool
    @State private var currentPage = 0

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    private var pages: [OnboardingPage] {[
        OnboardingPage(
            image: "leaf.circle.fill",
            title: "Welcome to LeafNode",
            subtitle: "Your personal plant health assistant",
            description: "Identify plant diseases instantly and get expert care advice.",
            color: leafGreen
        ),
        OnboardingPage(
            image: "camera.viewfinder",
            title: "Snap a Photo",
            subtitle: "Quick & Easy Diagnosis",
            description: "Take a photo of your plant's leaf and our AI will analyze it for diseases.",
            color: .blue
        ),
        OnboardingPage(
            image: "heart.text.square.fill",
            title: "Get Care Tips",
            subtitle: "Expert Advice at Your Fingertips",
            description: "Receive detailed treatment plans and prevention tips to keep your plants healthy.",
            color: .orange
        ),
        OnboardingPage(
            image: "books.vertical.fill",
            title: "Plant Library",
            subtitle: "Knowledge Base",
            description: "Browse our comprehensive plant database with care guides for hundreds of species.",
            color: .purple
        )
    ]}

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [pages[currentPage].color.opacity(0.15), Color(.systemBackground)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.5), value: currentPage)

            VStack(spacing: 0) {
                // Pages
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingPageView(page: pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Bottom section
                VStack(spacing: 20) {
                    // Page indicator
                    HStack(spacing: 8) {
                        ForEach(0..<pages.count, id: \.self) { index in
                            Circle()
                                .fill(index == currentPage ? pages[currentPage].color : Color.secondary.opacity(0.3))
                                .frame(width: index == currentPage ? 10 : 8, height: index == currentPage ? 10 : 8)
                                .animation(.spring(response: 0.3), value: currentPage)
                        }
                    }

                    // Buttons
                    HStack(spacing: 16) {
                        if currentPage < pages.count - 1 {
                            Button("Skip") {
                                completeOnboarding()
                            }
                            .foregroundStyle(.secondary)

                            Spacer()

                            Button {
                                withAnimation {
                                    currentPage += 1
                                }
                            } label: {
                                HStack {
                                    Text("Next")
                                    Image(systemName: "arrow.right")
                                }
                                .fontWeight(.semibold)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 32)
                                .padding(.vertical, 14)
                                .background(pages[currentPage].color)
                                .clipShape(Capsule())
                            }
                        } else {
                            Button {
                                completeOnboarding()
                            } label: {
                                Text("Get Started")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(pages[currentPage].color)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.bottom, 40)
            }
        }
    }

    private func completeOnboarding() {
        withAnimation(.spring(response: 0.5)) {
            hasCompletedOnboarding = true
        }
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
    }
}

struct OnboardingPage {
    let image: String
    let title: String
    let subtitle: String
    let description: String
    let color: Color
}

struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Icon
            Image(systemName: page.image)
                .font(.system(size: 100))
                .foregroundStyle(page.color)

            Spacer()
                .frame(height: 20)

            // Text
            VStack(spacing: 12) {
                Text(page.title)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text(page.subtitle)
                    .font(.title3)
                    .foregroundStyle(page.color)
                    .fontWeight(.medium)

                Text(page.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
            Spacer()
        }
        .padding()
    }
}
