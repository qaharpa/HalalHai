import UIKit
import Vision

/// What was found in a photo. All of this runs on the phone.
struct PhotoContents {
    var codes: [String] = []
    var text = ""
    var textConfidence: Float = 0
    var guess: VisualGuess?
}

enum PhotoReader {
    static func read(_ image: UIImage) async -> PhotoContents {
        await Task.detached(priority: .userInitiated) { readNow(image) }.value
    }

    private static func readNow(_ image: UIImage) -> PhotoContents {
        guard let cgImage = image.cgImage else { return PhotoContents() }
        var contents = PhotoContents()

        let barcodes = VNDetectBarcodesRequest()
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = true
        text.automaticallyDetectsLanguage = true
        // Which languages can be read depends on the iOS version.
        let wanted = ["en", "ar", "ur", "fr", "de", "es", "it", "nl", "tr", "id", "ms"]
        let available = (try? text.supportedRecognitionLanguages()) ?? []
        let usable = wanted.compactMap { code in available.first { $0 == code || $0.hasPrefix(code + "-") } }
        if !usable.isEmpty { text.recognitionLanguages = usable }
        let classify = VNClassifyImageRequest()

        // Run separately, so one failure doesn't lose the other results.
        for request in [barcodes, text, classify] as [VNRequest] {
            try? VNImageRequestHandler(cgImage: cgImage, orientation: CGImagePropertyOrientation(image.imageOrientation)).perform([request])
        }

        contents.codes = (barcodes.results ?? []).compactMap(\.payloadStringValue)
        let lines = (text.results ?? []).compactMap { $0.topCandidates(1).first }
        contents.text = lines.map(\.string).joined(separator: "\n")
        let letters = lines.reduce(0) { $0 + $1.string.count }
        if letters > 0 {
            contents.textConfidence = lines.reduce(0) { $0 + $1.confidence * Float($1.string.count) } / Float(letters)
        }
        contents.guess = guess(from: classify.results ?? [])
        return contents
    }

    private static let pork: Set<String> = ["bacon", "ham", "pork", "prosciutto", "pepperoni", "hotdog", "hot_dog"]
    private static let alcohol: Set<String> = ["beer", "wine", "wine_bottle", "red_wine", "white_wine", "champagne", "cocktail", "liquor", "whiskey", "margarita", "martini"]
    private static let meat: Set<String> = ["meat", "red_meat", "steak", "beef", "chicken", "poultry", "fried_chicken", "turkey", "lamb", "sausage", "salami", "hamburger", "burger", "meatball", "kebab", "ribs", "barbecue"]
    private static let seafood: Set<String> = ["seafood", "fish", "shellfish", "shellfish_prepared", "shrimp", "crab", "lobster", "oyster", "clam", "squid", "sushi", "sashimi", "salmon"]
    private static let plants: Set<String> = [
        "apple", "banana", "orange", "lemon", "lime", "grape", "grapes", "strawberry", "blueberry", "raspberry", "blackberry", "cherry", "peach", "pear", "plum", "mango", "pineapple",
        "watermelon", "melon", "kiwi", "pomegranate", "papaya", "coconut", "avocado", "tomato", "carrot", "broccoli", "cauliflower", "cucumber", "pepper", "bell_pepper", "chili_pepper", "corn", "potato", "sweet_potato", "onion", "garlic",
        "lettuce", "cabbage", "spinach", "eggplant", "pumpkin", "squash", "mushroom", "asparagus", "celery", "radish", "beet", "artichoke", "fruit", "vegetable", "fig", "date", "apricot"]
    private static let dishes: Set<String> = [
        "food", "dessert", "cake", "pastry", "baked_goods", "bread", "pizza", "pasta", "noodles", "soup", "stew", "salad", "sandwich", "candy", "chocolate", "ice_cream", "cookie", "pie", "drink", "juice", "coffee", "tea", "milkshake",
        "cheese", "dairy", "egg", "eggs", "rice", "curry", "taco", "burrito", "fries", "snack", "sauce", "jelly", "cereal", "pancake", "waffle", "donut", "cupcake", "smoothie"]

    /// Cautious on purpose: anything that could be a prepared dish is never called a plain plant.
    private static func guess(from results: [VNClassificationObservation]) -> VisualGuess? {
        func best(_ set: Set<String>, over minimum: Float) -> String? {
            results.filter { set.contains($0.identifier) && $0.confidence >= minimum }.max { $0.confidence < $1.confidence }?.identifier.replacingOccurrences(of: "_", with: " ")
        }
        if let label = best(pork, over: 0.3) { return VisualGuess(label: label, kind: .pork) }
        if let label = best(alcohol, over: 0.3) { return VisualGuess(label: label, kind: .alcohol) }
        if let label = best(meat, over: 0.3) { return VisualGuess(label: label, kind: .meat) }
        if let label = best(seafood, over: 0.3) { return VisualGuess(label: label, kind: .seafood) }
        let prepared = dishes.subtracting(["food"])
        if best(prepared, over: 0.15) == nil, let label = best(plants, over: 0.7) { return VisualGuess(label: label, kind: .plant) }
        if let label = best(prepared, over: 0.3) ?? best(plants.union(dishes), over: 0.4) { return VisualGuess(label: label, kind: .otherFood) }
        return nil
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
