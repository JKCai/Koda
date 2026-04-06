import SwiftUI
import AVFoundation

/// Full-screen zoomable image viewer with multiple image support.
/// Words are grouped by their `imageGroup` field; tapping a word auto-switches to its image.
struct FullScreenImageView: View {
    let images: [UIImage]
    let initialPage: Int
    let words: [Word]
    let themeColor: Color
    let onDismiss: () -> Void

    @State private var tts = TTSService()
    @State private var selectedWord: Word?
    @State private var currentPage: Int = 0

    // Zoom & pan
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private var image1Words: [Word] { words.filter { $0.imageGroup == 1 } }
    private var image2Words: [Word] { words.filter { $0.imageGroup == 2 } }

    private func imagePageIndex(for word: Word) -> Int {
        let group = word.imageGroup
        return group <= 1 ? 0 : min(1, images.count - 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Close button row
            HStack {
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .white.opacity(0.3))
                }
                .padding(.trailing, 16)
                .padding(.top, 8)
            }

            // Image area
            if images.count > 1 {
                TabView(selection: $currentPage) {
                    ForEach(Array(images.enumerated()), id: \.offset) { index, img in
                        zoomableImage(img)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .onChange(of: currentPage) {
                    withAnimation(.spring(response: 0.3)) {
                        scale = 1.0
                        lastScale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            } else if let img = images.first {
                zoomableImage(img)
            }

            // Word bar
            wordBar
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden()
        .onAppear { currentPage = initialPage }
    }

    // MARK: - Zoomable image

    private func zoomableImage(_ image: UIImage) -> some View {
        GeometryReader { geo in
            let imageSize = imageFitSize(image: image, in: geo.size)

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: imageSize.width, height: imageSize.height)
                .scaleEffect(scale)
                .offset(offset)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            scale = max(1.0, min(lastScale * value.magnification, 5.0))
                        }
                        .onEnded { _ in
                            lastScale = scale
                            if scale <= 1.0 {
                                withAnimation(.spring(response: 0.3)) {
                                    offset = .zero
                                    lastOffset = .zero
                                }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1.0 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.spring(response: 0.3)) {
                        if scale > 1.0 {
                            scale = 1.0
                            lastScale = 1.0
                            offset = .zero
                            lastOffset = .zero
                        } else {
                            scale = 2.5
                            lastScale = 2.5
                        }
                    }
                }
        }
    }

    // MARK: - Word bar

    private var wordBar: some View {
        VStack(spacing: 0) {
            // Selected word detail
            if let word = selectedWord {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(word.english)
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(word.ipa)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Text(word.mandarin)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                        Text(word.definition)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        tts.speak(word.english, language: .english)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.callout)
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(themeColor)
                            .clipShape(Circle())
                    }

                    Button {
                        tts.speak(word.mandarin, language: .mandarin)
                    } label: {
                        Text("zh")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(themeColor.opacity(0.6))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Word chips grouped by image
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if images.count > 1 {
                        imageLabel(1)
                    }
                    ForEach(image1Words) { word in
                        wordChip(word)
                    }

                    if images.count > 1 && !image2Words.isEmpty {
                        Divider()
                            .frame(height: 22)
                            .overlay(Color.white.opacity(0.2))
                            .padding(.horizontal, 2)
                        imageLabel(2)
                        ForEach(image2Words) { word in
                            wordChip(word)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
        .background(Color(.darkGray).opacity(0.95))
        .animation(.spring(response: 0.3), value: selectedWord?.id)
    }

    private func imageLabel(_ number: Int) -> some View {
        Text("\(number)")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(number == 1 ? themeColor : themeColor.opacity(0.6))
            .clipShape(Circle())
    }

    private func wordChip(_ word: Word) -> some View {
        let isSelected = selectedWord?.id == word.id

        return Button {
            tts.stop()
            selectedWord = word

            let targetPage = imagePageIndex(for: word)
            if currentPage != targetPage {
                withAnimation(.easeInOut(duration: 0.3)) {
                    currentPage = targetPage
                    scale = 1.0
                    lastScale = 1.0
                    offset = .zero
                    lastOffset = .zero
                }
            }

            tts.speak(word.english, language: .english)
        } label: {
            Text(word.english)
                .font(.caption.bold())
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? themeColor : .white.opacity(0.15))
                .foregroundStyle(isSelected ? .white : .white.opacity(0.9))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func imageFitSize(image: UIImage, in containerSize: CGSize) -> CGSize {
        let imgW = image.size.width
        let imgH = image.size.height
        guard imgW > 0, imgH > 0 else { return containerSize }
        let widthRatio = containerSize.width / imgW
        let heightRatio = containerSize.height / imgH
        let ratio = min(widthRatio, heightRatio)
        return CGSize(width: imgW * ratio, height: imgH * ratio)
    }
}
