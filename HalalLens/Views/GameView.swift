import SwiftUI

struct GameView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @AppStorage("gameBest") private var best = 0

    @State private var round: [GameFood] = []
    @State private var index = 0
    @State private var score = 0
    @State private var picked: HalalStatus?
    @State private var isBest = false

    private static let foods: [GameFood] = {
        guard let url = Bundle.main.url(forResource: "Game", withExtension: "json"),
              let data = try? Data(contentsOf: url), let foods = try? Game.foods(from: data) else {
            assertionFailure("Game.json is missing or damaged")
            return []
        }
        return foods
    }()

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 18) {
                        if round.indices.contains(index) {
                            question(round[index], scroller: scroller)
                        } else if !round.isEmpty {
                            finish
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    .id("top")
                }
                .onChange(of: index) { scroller.scrollTo("top", anchor: .top) }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(settings.t("game.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(settings.t("common.done")) { dismiss() } }
            }
        }
        .onAppear { if round.isEmpty { start() } }
    }

    // MARK: - One food

    @ViewBuilder private func question(_ food: GameFood, scroller: ScrollViewProxy) -> some View {
        HStack {
            pair(settings.t("game.question"), "\(index + 1)/\(round.count)")
            Spacer()
            pair(settings.t("game.score"), "\(score)")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        ProgressView(value: Double(index + (picked == nil ? 0 : 1)), total: Double(round.count)).accessibilityHidden(true)
        Text(food.picture).font(.system(size: 72)).accessibilityHidden(true)
        Text(words(food.name)).font(.title2.bold()).multilineTextAlignment(.center)
        card {
            ForEach(food.ingredients.indices, id: \.self) { i in
                if i > 0 { Divider() }
                Text(words(food.ingredients[i])).padding(.vertical, 9)
            }
        }
        if let picked {
            result(food, picked: picked).id("result")
        } else {
            Text(settings.t("game.ask")).font(.headline)
            HStack(spacing: 10) {
                ForEach([HalalStatus.halal, .doubtful, .haram], id: \.self) { status in
                    Button { answer(status, food: food, scroller: scroller) } label: {
                        VStack(spacing: 8) {
                            Image(systemName: status.symbol).font(.title3.bold())
                            Text(settings.t(status.titleKey)).font(.subheadline.bold()).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 84)
                        .background(status.sealColor, in: RoundedRectangle(cornerRadius: 18))
                    }
                }
            }
        }
    }

    @ViewBuilder private func result(_ food: GameFood, picked: HalalStatus) -> some View {
        let answer = food.answer, reasons = food.reasons
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                StatusSeal(status: answer, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t(picked == answer ? "game.right" : "game.wrong")).font(.headline)
                    pair(settings.t("game.itIs"), settings.t(answer.titleKey)).foregroundStyle(answer.color)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            card {
                if reasons.isEmpty { Text(settings.t("summary.clean")).padding(.vertical, 9) }
                ForEach(reasons.indices, id: \.self) { i in
                    if i > 0 { Divider() }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(words(reasons[i].name)).bold().foregroundStyle(reasons[i].level == .haram ? HalalStatus.haram.color : HalalStatus.doubtful.color)
                        Text(settings.t(reasons[i].reasonKey)).font(.subheadline)
                    }
                    .padding(.vertical, 9)
                }
            }
            wideButton(index == round.count - 1 ? "game.finish" : "game.next") {
                self.picked = nil
                index += 1
            }
        }
    }

    // MARK: - The score

    @ViewBuilder private var finish: some View {
        let line = "\(score)/\(round.count)"
        Text(score >= 8 ? "🏆" : score >= 5 ? "🌟" : "📖").font(.system(size: 80)).padding(.top, 24).accessibilityHidden(true)
        Text(line).font(.system(size: 56, weight: .bold)).environment(\.layoutDirection, .leftToRight)
        Text(settings.t(score >= 8 ? "game.great" : score >= 5 ? "game.good" : "game.learn")).font(.title3.bold()).multilineTextAlignment(.center)
        Group {
            if isBest { Text(settings.t("game.newBest")) } else { pair(settings.t("game.best"), "\(best)/\(round.count)") }
        }
        .foregroundStyle(.secondary)
        wideButton("game.again", action: start)
        ShareLink(item: settings.t("game.shareText").replacingOccurrences(of: "{score}", with: line) + "\n" + AppConfig.website.absoluteString) {
            Label(settings.t("game.share"), systemImage: "square.and.arrow.up").frame(minHeight: 44)
        }
        Text(settings.t("game.note")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
    }

    // MARK: - Pieces

    private func words(_ row: [String: String]) -> String { row[settings.language.rawValue] ?? row["en"] ?? "" }

    /// A label and its value, side by side. As one text, the number would land on the wrong side in Arabic and Urdu.
    private func pair(_ label: String, _ value: String) -> some View {
        HStack(spacing: 5) {
            Text(label)
            Text(value)
        }
        .accessibilityElement(children: .combine)
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func wideButton(_ key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(settings.t(key)).font(.headline).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.cobalt, in: Capsule())
        }
    }

    // MARK: - Playing

    private func start() {
        round = Game.newRound(from: Self.foods, last: round)
        index = 0
        score = 0
        picked = nil
        isBest = false
    }

    private func answer(_ status: HalalStatus, food: GameFood, scroller: ScrollViewProxy) {
        picked = status
        if status == food.answer { score += 1 }
        if index == round.count - 1, score > best {
            isBest = best > 0
            best = score
        }
        Task { withAnimation { scroller.scrollTo("result", anchor: .bottom) } }
    }
}
