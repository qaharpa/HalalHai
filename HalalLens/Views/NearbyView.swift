import MapKit
import SwiftUI

struct NearbyView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var widthClass
    @StateObject private var finder = PlaceFinder()
    @State private var kind = PlaceFinder.Kind.restaurants
    @State private var camera = MapCameraPosition.automatic
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var placeName = ""
    @State private var selected: UUID?
    @State private var hasLocated = false

    var body: some View {
        NavigationStack {
            GeometryReader { space in
                // A large iPad, an iPad on its side and an open iPhone Duo on its side have room for the map beside the list.
                let isWide = space.size.width >= 1000 || (space.size.width >= 700 && space.size.width > space.size.height)
                let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                layout {
                    map.frame(height: isWide ? nil : (space.size.width > 780 ? space.size.height * 0.45 : 300))
                    list.frame(width: isWide ? min(420, space.size.width * 0.5) : nil)
                }
            }
            .navigationTitle(settings.t("near.title"))
            .navigationBarTitleDisplayMode(.inline)
            // Without this, the map shows through the search box on small screens and its words cannot be read.
            .toolbarBackground(widthClass == .compact ? .visible : .automatic, for: .navigationBar)
            .toolbarBackground(widthClass == .compact ? AnyShapeStyle(Color(uiColor: .systemBackground)) : AnyShapeStyle(.bar), for: .navigationBar)
            .searchable(text: $placeName, prompt: settings.t(kind.searchKey))
            .autocorrectionDisabled()
            .onSubmit(of: .search) { search(named: placeName) }
        }
        .onAppear { finder.locate() }
        #if DEBUG
        .task {
            // Used by the cloud build to photograph a search.
            guard let words = UserDefaults.standard.string(forKey: "demoSearch") else { return }
            try? await Task.sleep(for: .seconds(6))
            placeName = words
            search(named: words)
        }
        #endif
        .onChange(of: finder.location) { _, location in
            guard let location, !hasLocated else { return }
            hasLocated = true
            let region = MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 6000, longitudinalMeters: 6000)
            camera = .region(region)
            visibleRegion = region
            finder.search(kind, region: region)
        }
        .onChange(of: kind) { _, _ in
            if finder.state != .idle { search(named: placeName) }
        }
    }

    private var map: some View {
        Map(position: $camera, selection: $selected) {
            UserAnnotation()
            ForEach(finder.places) { place in
                Marker(place.name, systemImage: kind.symbol, coordinate: place.coordinate)
                    .tint(Theme.deep)
                    .tag(place.id)
            }
        }
        .onMapCameraChange(frequency: .onEnd) { visibleRegion = $0.region }
        .overlay(alignment: .bottom) {
            Button(settings.t("near.searchArea")) {
                placeName = ""
                finder.search(kind, region: visibleRegion)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.deep)
            .padding(.bottom, 28)
            .disabled(finder.state == .loading)
        }
    }

    private var list: some View {
        ScrollViewReader { scroll in
            List {
                Section {
                    Picker("", selection: $kind) {
                        ForEach(PlaceFinder.Kind.allCases) { Text(settings.t($0.titleKey)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    // Shown before the places, so nobody mistakes them for checked ones.
                    Label(settings.t("near.note"), systemImage: "exclamationmark.circle")
                        .font(.subheadline)
                    if finder.isDenied {
                        Text(settings.t("near.denied")).font(.subheadline)
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            Button(settings.t("scan.openSettings")) { openURL(url) }
                        }
                    }
                    switch finder.state {
                    case .loading: ProgressView().frame(maxWidth: .infinity)
                    case .failed: Text(settings.t("near.error"))
                    case .loaded where finder.places.isEmpty: Text(settings.t("near.none"))
                    default: EmptyView()
                    }
                    if finder.state != .idle, finder.state != .loading,
                       let google = finder.googleMaps(kind, typed: placeName.trimmingCharacters(in: .whitespacesAndNewlines)) {
                        Link(destination: google) { Label(settings.t("near.google"), systemImage: "arrow.up.right.square") }
                    }
                    ForEach(finder.places) { place in
                        row(place)
                            .id(place.id)
                            .listRowBackground(selected == place.id ? Theme.brand.opacity(0.15) : nil)
                    }
                }
            }
            .contentMargins(.top, 12, for: .scrollContent)
            .readableWidth()
            .onChange(of: selected) { _, id in
                if let id { withAnimation { scroll.scrollTo(id, anchor: .top) } }
            }
        }
    }

    private func row(_ place: HalalPlace) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(place.name).font(.headline)
            if let address = place.address { Text(address).font(.subheadline).foregroundStyle(.secondary) }
            if let metres = finder.distance(to: place) {
                Text(Measurement(value: metres, unit: UnitLength.meters), format: .measurement(width: .abbreviated, usage: .road))
                    .font(.subheadline)
            }
            HStack(spacing: 24) {
                Button(settings.t("near.directions")) { place.item.openInMaps(launchOptions: nil) }
                if let phone = place.item.phoneNumber,
                   let url = URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) {
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Button(settings.t("near.call")) { openURL(url) }
                    } else {
                        Text(phone).textSelection(.enabled).environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
            // Without this style, tapping anywhere in a list row presses every button in it.
            .buttonStyle(.borderless)
            .padding(.top, 4)
        }
        .padding(.vertical, 4)
    }

    private func search(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { camera = .automatic } // Lets the map frame the new results.
        finder.search(kind, region: visibleRegion, typed: name)
    }
}
