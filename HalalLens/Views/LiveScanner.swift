import SwiftUI
import VisionKit

/// Lets the shutter button reach the camera.
@MainActor
final class CameraLink: ObservableObject {
    fileprivate weak var scanner: DataScannerViewController?

    func takePhoto() async -> UIImage? {
        guard let scanner, scanner.isScanning else { return nil }
        return try? await scanner.capturePhoto()
    }
}

/// Apple's live camera view, which spots barcodes and QR codes as you point at them.
struct LiveScanner: UIViewControllerRepresentable {
    var isActive: Bool
    var link: CameraLink
    var onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .itf14, .gs1DataBar, .code128, .qr, .dataMatrix])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: false,
            isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        link.scanner = scanner
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        if isActive, !scanner.isScanning { try? scanner.startScanning() }
        if !isActive, scanner.isScanning { scanner.stopScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in addedItems {
                if let payload = code.payloadStringValue {
                    onCode(payload)
                    return
                }
            }
        }
    }
}
