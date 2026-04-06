import SwiftUI

struct ProPromptView: View {
    let isLoading: Bool
    let onContinue: () -> Void

    @State private var appeared = false

    private let benefits: [(String, String)] = [
        ("bolt.fill",      "Unlimited energy — learn as much as you want"),
        ("nosign",         "Ad-free experience"),
        ("globe",          "All worlds unlocked simultaneously"),
        ("snowflake",      "5 streak freezes (vs 2 on free)"),
        ("arrow.down.circle.fill", "Offline mode — download scenes"),
    ]

    var body: some View {
        ZStack {
        Color(.systemBackground).ignoresSafeArea()
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 28) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "star.circle.fill")
                            .font(.system(size: 64))
                            .foregroundStyle(.orange)
                            .scaleEffect(appeared ? 1 : 0.5)
                            .opacity(appeared ? 1 : 0)

                        Text("Try Koda Pro")
                            .font(.largeTitle.bold())
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 16)

                        VStack(spacing: 4) {
                            Text("$6.99 / month  ·  $49.99 / year")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text("Cancel anytime")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .opacity(appeared ? 1 : 0)
                    }

                    // Benefits list
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(benefits.indices, id: \.self) { i in
                            HStack(spacing: 14) {
                                Image(systemName: benefits[i].0)
                                    .font(.body.bold())
                                    .foregroundStyle(.orange)
                                    .frame(width: 24)
                                Text(benefits[i].1)
                                    .font(.subheadline)
                            }
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 12)
                            .animation(
                                .spring(response: 0.5).delay(0.15 + Double(i) * 0.07),
                                value: appeared
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                    // Free tier reminder
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                        Text("Free tier: 5 energy/day, all content accessible, light ads.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .opacity(appeared ? 1 : 0)
                }
                .padding(.horizontal, 28)
                .padding(.top, 60)
                .padding(.bottom, 24)
            }

            // Bottom CTA
            VStack(spacing: 12) {
                Button {
                    // TODO: Trigger StoreKit purchase in Phase 7
                    onContinue()
                } label: {
                    Text("Start free trial")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Button {
                    onContinue()
                } label: {
                    if isLoading {
                        ProgressView()
                    } else {
                        Text("Maybe later — start for free")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(isLoading)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 48)
            .padding(.top, 16)
            .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.75).delay(0.1)) {
                appeared = true
            }
        }
        } // ZStack
    }
}
