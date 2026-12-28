import SwiftUI

/// The first screen: what the app does, and the two things to do with it.
struct HomeView: View {
    @EnvironmentObject private var settings: AppSettings
    var onScan: () -> Void
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var isPlaying = false

    var body: some View {
        GeometryReader { space in
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 12)
                    AppMark().frame(width: 140, height: 140)
                    Text(settings.t("app.name"))
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(settings.t("welcome.text"))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 380)
                    VStack(spacing: 12) {
                        Button(action: onScan) {
                            Label(settings.t("welcome.scan"), systemImage: "barcode.viewfinder")
                                .font(.headline)
                                .frame(maxWidth: 300, minHeight: 54)
                                .foregroundStyle(Theme.deep)
                                .background(.white, in: Capsule())
                        }
                        Button { isPlaying = true } label: {
                            Label(settings.t("game.play"), systemImage: "gamecontroller")
                                .font(.headline)
                                .frame(maxWidth: 300, minHeight: 54)
                                .overlay { Capsule().strokeBorder(.white.opacity(0.75), lineWidth: 1.5) }
                                .contentShape(Capsule())
                        }
                    }
                    .padding(.top, 10)
                    Spacer(minLength: 12)
                    Text(settings.t("welcome.by")).font(.footnote)
                }
                .foregroundStyle(.white)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: space.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        // On an iPad the tabs are at the top, so the colour goes down to the bottom edge too.
        .background(Theme.deep.ignoresSafeArea(edges: widthClass == .regular ? .all : .top))
        .toolbarBackground(.visible, for: .tabBar)
        .sheet(isPresented: $isPlaying) {
            GameView()
                .environmentObject(settings)
                .localized(settings)
        }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "demoGame") { isPlaying = true } }
        #endif
    }
}

/// The app's sign: a scanning frame around a khatam star with a tick.
private struct AppMark: View {
    var body: some View {
        GeometryReader { space in
            let side = min(space.size.width, space.size.height)
            ZStack {
                Corners().stroke(.white, style: StrokeStyle(lineWidth: side * 0.034, lineCap: .round, lineJoin: .round))
                KhatamStar().fill(.white).frame(width: side * 0.62, height: side * 0.62)
                Image(systemName: "checkmark")
                    .font(.system(size: side * 0.25, weight: .bold))
                    .foregroundStyle(HalalStatus.halal.sealColor)
            }
            .frame(width: side, height: side)
        }
        // The tick must not flip in Arabic and Urdu.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private struct Corners: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let a = rect.width * 0.12, b = rect.width * 0.88, c = rect.width * 0.28, d = rect.width * 0.72
            for line in [[(a, c), (a, a), (c, a)], [(d, a), (b, a), (b, c)], [(b, d), (b, b), (d, b)], [(c, b), (a, b), (a, d)]] {
                path.addLines(line.map { CGPoint(x: rect.minX + $0.0, y: rect.minY + $0.1) })
            }
            return path
        }
    }
}
