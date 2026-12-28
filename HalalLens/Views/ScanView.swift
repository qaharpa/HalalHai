import AVFoundation
import PhotosUI
import SwiftUI
import VisionKit

struct ScanView: View {
    private enum Camera { case starting, ready, denied, unavailable }

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var history: HistoryStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var widthClass

    @StateObject private var model = ScanModel()
    @StateObject private var link = CameraLink()
    @State private var camera = Camera.starting
    @State private var isVisible = false
    @State private var isTyping = false
    @State private var pickedPhoto: PhotosPickerItem?

    private var isScanning: Bool {
        isVisible && scenePhase == .active && !model.isChecking && model.result == nil && model.message == nil && !isTyping
    }

    var body: some View {
        VStack(spacing: 0) {
            viewfinder
            controls
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .toolbarBackground(.visible, for: .tabBar)
        .task { await prepareCamera() }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onChange(of: scenePhase) { _, phase in
            // The person may have just allowed the camera in Settings.
            if phase == .active, camera == .denied { Task { await prepareCamera() } }
        }
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            pickedPhoto = nil
            Task { await load(item) }
        }
        .sheet(item: $model.result, onDismiss: { model.finished() }) { record in
            ResultView(recordID: record.id)
                .environmentObject(settings)
                .environmentObject(history)
                .localized(settings)
        }
        .sheet(isPresented: $isTyping) {
            IngredientsEditor(text: "") { text in
                isTyping = false
                // Wait for this sheet to close before opening the result.
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    model.typed(text, history: history)
                }
            }
            .environmentObject(settings)
            .localized(settings)
        }
        .alert(settings.t(model.message?.titleKey ?? "error.title"),
               isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil; model.finished() } }),
               presenting: model.message) { message in
            if let url = message.website {
                Button(settings.t("qr.open")) { openURL(url) }
            }
            Button(settings.t("common.ok"), role: .cancel) {}
        } message: { message in
            Text(settings.t(message.textKey))
        }
    }

    // MARK: - Camera area

    @ViewBuilder private var viewfinder: some View {
        ZStack {
            switch camera {
            case .starting:
                Color.black
            case .ready:
                LiveScanner(isActive: isScanning, link: link) { model.scanned($0, history: history) }
            case .denied:
                notice("scan.denied", showsSettings: true)
            case .unavailable:
                notice("scan.noCamera", showsSettings: false)
            }
            if model.isChecking {
                ProgressView(settings.t("scan.checking"))
                    .tint(.white)
                    .foregroundStyle(.white)
                    .padding(20)
                    .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black, ignoresSafeAreaEdges: [])
        .clipped()
    }

    private func notice(_ key: String, showsSettings: Bool) -> some View {
        VStack(spacing: 16) {
            Text(settings.t(key)).multilineTextAlignment(.center)
            if showsSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Button(settings.t("scan.openSettings")) { openURL(url) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.deep)
            }
        }
        .foregroundStyle(.white)
        .padding(32)
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: 14) {
            if camera == .ready {
                Text(settings.t("scan.hint"))
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
            }
            HStack {
                PhotosPicker(selection: $pickedPhoto, matching: .images) {
                    sideLabel("scan.upload", symbol: "photo.on.rectangle")
                }
                .frame(maxWidth: .infinity)
                shutter
                Button { isTyping = true } label: { sideLabel("scan.type", symbol: "keyboard") }
                    .frame(maxWidth: .infinity)
            }
            .disabled(model.isChecking)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        // Stops above the tab bar, so the tab names keep their contrast. On an iPad the tabs are at the top.
        .background(Theme.deep, ignoresSafeAreaEdges: widthClass == .regular ? .bottom : [])
    }

    private var shutter: some View {
        Button {
            Task {
                if let photo = await link.takePhoto() {
                    model.photographed(photo, history: history)
                } else {
                    model.message = ScanModel.Message(textKey: "error.camera")
                }
            }
        } label: {
            ZStack {
                KhatamStar().stroke(.white, lineWidth: 3)
                KhatamStar().fill(.white).padding(8)
            }
            .frame(width: 82, height: 82)
            .opacity(camera == .ready ? 1 : 0.35)
        }
        .disabled(camera != .ready)
        .accessibilityLabel(settings.t("scan.takePhoto"))
    }

    private func sideLabel(_ key: String, symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2).frame(height: 28)
            Text(settings.t(key)).font(.footnote)
        }
        .foregroundStyle(.white)
        .frame(minWidth: 64, minHeight: 56)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func prepareCamera() async {
        guard DataScannerViewController.isSupported else {
            camera = .unavailable
            return
        }
        let allowed = await AVCaptureDevice.requestAccess(for: .video)
        camera = allowed ? (DataScannerViewController.isAvailable ? .ready : .unavailable) : .denied
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            model.message = ScanModel.Message(textKey: "error.photo")
            return
        }
        model.photographed(image, history: history)
    }
}
