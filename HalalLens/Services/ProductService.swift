import Foundation

enum LookupError: Error {
    case offline, notFound, server

    var messageKey: String {
        switch self {
        case .offline: return "error.offline"
        case .notFound: return "error.notFound"
        case .server: return "error.server"
        }
    }
}

struct Alternative: Identifiable, Equatable {
    var id: String
    var name: String
    var brand: String?
    var imageURL: URL?
    var isLocal: Bool
    var page: URL { AppConfig.productDatabase.appendingPathComponent("product/\(id)") }
}

/// Reads product details from Open Food Facts, and from its sister database for skin care, Open Beauty Facts.
struct ProductService {
    private static let fields = "code,product_name,product_name_en,brands,image_front_small_url,ingredients_text,ingredients_text_en,categories_tags,labels_tags,additives_tags,allergens_tags,traces_tags,countries_tags"

    private struct Product: Decodable {
        var code: String?
        var product_name: String?
        var product_name_en: String?
        var brands: String?
        var image_front_small_url: String?
        var ingredients_text: String?
        var ingredients_text_en: String?
        var categories_tags: [String]?
        var labels_tags: [String]?
        var additives_tags: [String]?
        var allergens_tags: [String]?
        var traces_tags: [String]?
        var countries_tags: [String]?

        func input(code scanned: String) -> CheckInput {
            var input = CheckInput(source: .barcode)
            input.code = scanned
            input.productName = first(product_name_en, product_name)
            input.brand = first(brands)
            input.imageURL = image_front_small_url
            input.ingredients = first(ingredients_text_en, ingredients_text).map(TextTools.withoutMarks)
            input.categories = categories_tags ?? []
            input.additives = additives_tags ?? []
            input.allergens = allergens_tags ?? []
            input.traces = traces_tags ?? []
            input.certifiedHalal = (labels_tags ?? []).contains("en:halal")
            input.languageSupported = LanguageCheck.isSupported(input.ingredients)
            return input
        }

        func beautyInput(code: String) -> CheckInput {
            var input = input(code: code)
            input.kind = .beauty
            input.vegan = (labels_tags ?? []).contains("en:vegan")
            return input
        }

        private func first(_ values: String?...) -> String? {
            values.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
        }
    }
    private struct ProductReply: Decodable { var product: Product? }
    private struct SearchReply: Decodable { var products: [Product]? }

    func product(code: String) async throws -> CheckInput {
        do { return try await foodProduct(code: code) } catch LookupError.notFound { return try await beautyProduct(code: code) }
    }

    private func foodProduct(code: String) async throws -> CheckInput {
        let reply: ProductReply = try await get("api/v2/product/\(code).json", [URLQueryItem(name: "fields", value: Self.fields)])
        guard let product = reply.product else { throw LookupError.notFound }
        let input = product.input(code: code)
        // Now and then a cosmetic is filed under food by mistake.
        return BeautyChecker.looksLikeBeauty(input.ingredients) ? product.beautyInput(code: code) : input
    }

    private func beautyProduct(code: String) async throws -> CheckInput {
        let reply: ProductReply
        do {
            reply = try await get("api/v2/product/\(code).json", [URLQueryItem(name: "fields", value: Self.fields)], from: AppConfig.beautyDatabase)
        } catch LookupError.server {
            // The food database has already answered, so "not found" is the useful thing to say.
            throw LookupError.notFound
        }
        guard let product = reply.product else { throw LookupError.notFound }
        return product.beautyInput(code: code)
    }

    /// Halal-certified products in the same category, starting with the closest match.
    /// The database allows few searches a minute, so this stops after three.
    func alternatives(to input: CheckInput) async throws -> [Alternative] {
        let country = Self.countryTag
        for category in input.categories.reversed().prefix(3) {
            let reply: SearchReply = try await get("api/v2/search", [
                URLQueryItem(name: "categories_tags", value: category),
                URLQueryItem(name: "labels_tags", value: "en:halal"),
                URLQueryItem(name: "fields", value: Self.fields),
                URLQueryItem(name: "page_size", value: "50"),
            ])
            let found = (reply.products ?? []).compactMap { product -> Alternative? in
                guard let code = product.code, code != input.code else { return nil }
                let details = product.input(code: code)
                // A halal label alone isn't enough: skip anything our own rules flag as haram.
                guard let name = details.productName, HalalAnalyzer.analyze(details).status == .halal else { return nil }
                return Alternative(id: code, name: name, brand: details.brand,
                                   imageURL: details.imageURL.flatMap(URL.init(string:)),
                                   isLocal: country.map { (product.countries_tags ?? []).contains($0) } ?? false)
            }
            if !found.isEmpty {
                return Array((found.filter(\.isLocal) + found.filter { !$0.isLocal }).prefix(10))
            }
        }
        return []
    }

    /// For example "en:australia".
    private static var countryTag: String? {
        guard let region = Locale.current.region?.identifier,
              let name = Locale(identifier: "en").localizedString(forRegionCode: region) else { return nil }
        return "en:" + name.lowercased().replacingOccurrences(of: " ", with: "-")
    }

    private func get<Reply: Decodable>(_ path: String, _ query: [URLQueryItem], from database: URL = AppConfig.productDatabase) async throws -> Reply {
        let url = database.appendingPathComponent(path).appending(queryItems: query)
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue(AppConfig.userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data, response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code) {
            throw LookupError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw LookupError.server
        }
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: break
        case 404: throw LookupError.notFound
        default: throw LookupError.server
        }
        do { return try JSONDecoder().decode(Reply.self, from: data) } catch { throw LookupError.server }
    }
}
