import CoreLocation
import MapKit
import SwiftUI

struct HalalPlace: Identifiable {
    let id = UUID()
    let item: MKMapItem
    var name: String { item.name ?? "" }
    var address: String? { item.placemark.title }
    var coordinate: CLLocationCoordinate2D { item.placemark.coordinate }
}

/// Finds places through Apple Maps, and the phone's location when allowed.
@MainActor
final class PlaceFinder: NSObject, ObservableObject {
    enum Kind: String, CaseIterable, Identifiable {
        case restaurants, shops
        var id: String { rawValue }
        var titleKey: String { "near." + rawValue }
        var symbol: String { self == .restaurants ? "fork.knife" : "cart" }
        var searchKey: String { self == .restaurants ? "near.search" : "near.searchShops" }
        var categories: [MKPointOfInterestCategory] {
            self == .restaurants ? [.restaurant, .cafe, .bakery, .foodMarket] : [.foodMarket, .store, .bakery]
        }
        var searches: [String] { self == .restaurants ? ["halal restaurant"] : ["halal butcher", "halal grocery"] }
    }
    enum State: Equatable { case idle, loading, loaded, failed }

    @Published private(set) var places: [HalalPlace] = []
    @Published private(set) var state = State.idle
    @Published private(set) var location: CLLocation?
    @Published private(set) var isDenied = false
    /// Google Maps ignores the position in a link when a name is searched, so it needs the suburb in words.
    private var suburb: String?

    private let manager = CLLocationManager()
    private var searchTask: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func locate() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: isDenied = true
        default:
            isDenied = false
            manager.requestLocation()
        }
    }

    /// Searches the map area. What's typed can be a place's name or a suburb, so both are looked for:
    /// places with that name around here first, then halal places in a suburb or city called that.
    func search(_ kind: Kind, region: MKCoordinateRegion?, typed: String = "") {
        searchTask?.cancel()
        state = .loading
        searchTask = Task {
            var found: [HalalPlace] = []
            var succeeded = false
            var named: [HalalPlace] = []
            if !typed.isEmpty, let centre = location?.coordinate ?? region?.center {
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = typed
                request.resultTypes = .pointOfInterest
                request.pointOfInterestFilter = MKPointOfInterestFilter(including: kind.categories)
                request.region = MKCoordinateRegion(center: centre, latitudinalMeters: 60_000, longitudinalMeters: 60_000)
                if #available(iOS 18.0, *) { request.regionPriority = .required }
                do {
                    named = try await MKLocalSearch(request: request).start().mapItems.map(HalalPlace.init(item:))
                    succeeded = true
                } catch let error as MKError where error.code == .placemarkNotFound {
                    succeeded = true
                } catch {}
                if Task.isCancelled { return }
            }
            for words in kind.searches {
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = typed.isEmpty ? words : words + " " + typed
                request.resultTypes = .pointOfInterest
                if typed.isEmpty, let region { request.region = region }
                do {
                    let response = try await MKLocalSearch(request: request).start()
                    succeeded = true
                    found += response.mapItems.map(HalalPlace.init(item:))
                } catch let error as MKError where error.code == .placemarkNotFound {
                    succeeded = true // The search worked and found nothing.
                } catch {}
                if Task.isCancelled { return }
            }
            // Apple also returns places that only resemble the name. Those are used only when there is nothing better.
            let matching = named.filter { Self.name($0.name, matches: typed) }
            let first = matching.isEmpty && found.isEmpty ? named : matching
            var seen = Set<String>()
            places = (sorted(first) + sorted(found)).filter { seen.insert($0.name + ($0.address ?? "")).inserted }
            state = succeeded ? .loaded : .failed
        }
    }

    /// "el jannah" matches "El-Jannah Granville".
    static func name(_ name: String, matches typed: String) -> Bool {
        func parts(_ text: String) -> [String] {
            text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                .replacingOccurrences(of: "['’]", with: "", options: .regularExpression)
                .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        }
        let whole = parts(name).joined(), wanted = parts(typed)
        return !wanted.isEmpty && wanted.allSatisfy(whole.contains)
    }

    /// The same search in Google Maps, which knows some places that Apple Maps leaves out.
    func googleMaps(_ kind: Kind, typed: String) -> URL? {
        let words = kind == .restaurants ? "halal restaurant" : "halal butcher"
        let query = typed.isEmpty ? words : [words, typed, suburb.map { "near " + $0 }].compactMap { $0 }.joined(separator: " ")
        if let here = location?.coordinate, let path = query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) {
            return URL(string: String(format: "https://www.google.com/maps/search/%@/@%.4f,%.4f,14z", locale: Locale(identifier: "en_US_POSIX"), path, here.latitude, here.longitude))
        }
        var link = URLComponents(string: "https://www.google.com/maps/search/")
        link?.queryItems = [URLQueryItem(name: "api", value: "1"), URLQueryItem(name: "query", value: query)]
        return link?.url
    }

    private func findSuburb(_ location: CLLocation) {
        guard suburb == nil else { return }
        Task {
            guard let place = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en")).first else { return }
            suburb = [place.locality, place.administrativeArea].compactMap { $0 }.joined(separator: ", ")
        }
    }

    func distance(to place: HalalPlace) -> CLLocationDistance? {
        location?.distance(from: CLLocation(latitude: place.coordinate.latitude, longitude: place.coordinate.longitude))
    }

    private func sorted(_ places: [HalalPlace]) -> [HalalPlace] {
        guard location != nil else { return places }
        return places.sorted { (distance(to: $0) ?? 0) < (distance(to: $1) ?? 0) }
    }
}

extension PlaceFinder: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            // Asking for permission is left to locate(), when the Nearby tab opens.
            if status != .notDetermined { self.locate() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let latest = locations.last
        Task { @MainActor in
            self.location = latest
            if let latest { self.findSuburb(latest) }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // The map still works without a location.
    }
}
