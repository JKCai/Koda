import SwiftUI

/// Three-star rating display (0–3 filled stars).
struct StarRating: View {
    let stars: Int
    var maxStars: Int = 3
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...maxStars, id: \.self) { index in
                Image(systemName: index <= stars ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(index <= stars ? .yellow : .secondary)
            }
        }
    }
}

#Preview {
    VStack {
        StarRating(stars: 3)
        StarRating(stars: 2)
        StarRating(stars: 0)
    }
    .padding()
}
