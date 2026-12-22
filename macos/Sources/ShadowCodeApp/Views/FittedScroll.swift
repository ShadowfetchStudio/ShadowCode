import SwiftUI

/// Content at its own height, up to `maxHeight`; taller content scrolls. (A plain scroll view
/// takes all the height it is offered, which left blank space.)
struct FittedScroll<Content: View>: View {
    let maxHeight: CGFloat
    /// Used until the content is measured.
    var estimate: CGFloat = 20
    @ViewBuilder let content: Content
    @State private var measured: CGFloat?

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(maxHeight, measured ?? estimate))
    }
}
