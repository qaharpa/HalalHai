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
        var searches: [String] { self == .restaurants ? ["halal restaurant"] : ["halal butcher", "halal grocery"] }
    }
    enum State: Equatable { case idle, loading, loaded, failed }

    @Published private(set) var places: [HalalPlace] = []
    @Published private(set) var state = State.idle
    @Published private(set) var location: CLLocation?
    @Published private(set) var isDenied = false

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

    /// Searches the map area, or a named suburb or city.
    func search(_ kind: Kind, region: MKCoordinateRegion?, placeName: String = "") {
        searchTask?.cancel()
        state = .loading
        searchTask = Task {
            var found: [HalalPlace] = []
            var succeeded = false
            for words in kind.searches {
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = placeName.isEmpty ? words : words + " " + placeName
                request.resultTypes = .pointOfInterest
                if placeName.isEmpty, let region { request.region = region }
                do {
                    let response = try await MKLocalSearch(request: request).start()
                    succeeded = true
                    found += response.mapItems.map(HalalPlace.init(item:))
                } catch let error as MKError where error.code == .placemarkNotFound {
                    succeeded = true // The search worked and found nothing.
                } catch {}
                if Task.isCancelled { return }
            }
            var seen = Set<String>()
            places = sorted(found.filter { seen.insert($0.name + ($0.address ?? "")).inserted })
            state = succeeded ? .loaded : .failed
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
        Task { @MainActor in self.location = latest }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // The map still works without a location.
    }
}
