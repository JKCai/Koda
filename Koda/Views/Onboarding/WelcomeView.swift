import SwiftUI

struct WelcomeView: View {
    let onContinue: () -> Void

    @State private var currentSlide = 0

    private let slides: [Slide] = [
        Slide(
            icon: "photo.on.rectangle.angled",
            title: "Learn words\nin context",
            body: "Every word lives inside a real scene — a fish market, a Sunday BBQ, a cocktail bar. Your brain remembers pictures, not lists.",
            background: Color(red: 0.98, green: 0.94, blue: 0.88)
        ),
        Slide(
            icon: "flame.fill",
            title: "10 minutes a day\nstays forever",
            body: "Drag & drop, visual quizzes, and spaced repetition make sure words stick. Streaks, stars, and energy keep it fun.",
            background: Color(red: 0.88, green: 0.94, blue: 0.98)
        ),
        Slide(
            icon: "globe.asia.australia.fill",
            title: "Built for life\nin Australia",
            body: "AFL slang, Bunnings vocab, Melbourne coffee culture, Aussie pub etiquette. The words Duolingo forgot to teach you.",
            background: Color(red: 0.90, green: 0.98, blue: 0.90)
        ),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Slide content
            TabView(selection: $currentSlide) {
                ForEach(slides.indices, id: \.self) { index in
                    SlideView(slide: slides[index])
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: currentSlide)

            // Bottom controls
            VStack(spacing: 20) {
                // Dot indicators
                HStack(spacing: 8) {
                    ForEach(slides.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == currentSlide ? Color.orange : Color.secondary.opacity(0.3))
                            .frame(width: index == currentSlide ? 24 : 8, height: 8)
                            .animation(.spring(response: 0.3), value: currentSlide)
                    }
                }

                // CTA button
                Button {
                    if currentSlide < slides.count - 1 {
                        withAnimation { currentSlide += 1 }
                    } else {
                        onContinue()
                    }
                } label: {
                    Text(currentSlide < slides.count - 1 ? "Next" : "Find my level")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                // Skip
                if currentSlide < slides.count - 1 {
                    Button("Skip intro") {
                        onContinue()
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
            .padding(.top, 24)
            .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
        }
        .ignoresSafeArea(edges: .top)
    }
}

// MARK: - Slide model & view

private struct Slide {
    let icon: String        // SF Symbol name
    let title: String
    let body: String
    let background: Color
}

private struct SlideView: View {
    let slide: Slide

    var body: some View {
        ZStack {
            slide.background.ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                Image(systemName: slide.icon)
                    .font(.system(size: 64, weight: .medium))
                    .foregroundStyle(.primary)

                VStack(spacing: 16) {
                    Text(slide.title)
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(slide.body)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 32)

                Spacer()
                Spacer()
            }
        }
    }
}
