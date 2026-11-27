import SwiftUI

/// A thin progress bar: a 3 pt track with a slightly thicker 5 pt fill.
struct ThinProgressBar: View {
    let fraction: Double  // 0...1

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary)
                    .frame(height: 3)
                Capsule()
                    .fill(.tint)
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1), height: 5)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 5)
        .animation(.linear(duration: 0.3), value: fraction)
    }
}
