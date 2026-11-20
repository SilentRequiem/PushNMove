import AVFoundation
import PhotosUI
import SwiftUI
import UIKit
import Vision
import VisionKit

struct LevelQRScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )

        scanner.delegate = context.coordinator

        DispatchQueue.main.async {
            try? scanner.startScanning()
        }
        return scanner
    }

    func updateUIViewController(
        _ controller: DataScannerViewController,
        context: Context
    ) {}

    static func dismantleUIViewController(
        _ controller: DataScannerViewController,
        coordinator: Coordinator
    ) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCode: onCode)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        private var hasScanned = false

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            for item in addedItems {
                accept(item)
            }
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didTapOn item: RecognizedItem
        ) {
            accept(item)
        }

        private func accept(_ item: RecognizedItem) {
            guard !hasScanned,
                  case .barcode(let barcode) = item,
                  let text = barcode.payloadStringValue,
                  LevelDeepLink.code(from: text) != nil else {
                return
            }

            hasScanned = true
            onCode(text)
        }
    }
}

struct LevelImportView: View {
    let library: CustomLevelLibrary
    let initialCode: String
    let onImported: (SavedCustomLevel) -> Void

    init(
        library: CustomLevelLibrary,
        initialCode: String = "",
        onImported: @escaping (SavedCustomLevel) -> Void
    ) {
        self.library = library
        self.initialCode = initialCode
        self.onImported = onImported
    }

    @Environment(\.dismiss) private var dismiss

    @State private var inputCode = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var status = "Scan a QR, select a screenshot, or paste a shared code."

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 45))
                        .foregroundStyle(.blue)

                    Text(status)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 12) {
                        if DataScannerViewController.isSupported {
                            Button("Scan Camera") {
                                requestCameraAccess()
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        PhotosPicker(
                            selection: $selectedPhoto,
                            matching: .images
                        ) {
                            Label("Choose QR Image", systemImage: "photo")
                        }
                        .buttonStyle(.bordered)
                    }

                    TextField("Paste a Push N' Move sharing code", text: $inputCode)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(maxWidth: 500)

                    HStack {
                        Button("Paste") {
                            inputCode = UIPasteboard.general.string ?? ""
                        }

                        Button("Import Code") {
                            importCode(inputCode)
                        }
                        .disabled(inputCode.isEmpty)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Import QR Level")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingCamera) {
            NavigationStack {
                LevelQRScannerView { code in
                    showingCamera = false
                    importCode(code)
                }
                .navigationTitle("Scan a QR Code")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cancel") {
                            showingCamera = false
                        }
                    }
                }
            }
        }
        .onAppear {
            inputCode = initialCode
            if !initialCode.isEmpty {
                status = "Shared level link received. Tap Import Code to save it."
            }
        }
        .onChange(of: initialCode) { _, newCode in
            inputCode = newCode
        }
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }

            Task {
                await scanPhoto(item)
            }
        }
    }

    private func requestCameraAccess() {
        Task { @MainActor in
            let permitted: Bool

            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                permitted = true
            case .notDetermined:
                permitted = await AVCaptureDevice.requestAccess(for: .video)
            case .denied, .restricted:
                permitted = false
            @unknown default:
                permitted = false
            }

            if permitted && DataScannerViewController.isAvailable {
                showingCamera = true
            } else {
                status = "Camera scanning is unavailable. Try a QR image or pasted code."
            }
        }
    }

    @MainActor
    private func scanPhoto(_ item: PhotosPickerItem) async {
        defer { selectedPhoto = nil }

        guard let data = try? await item.loadTransferable(type: Data.self) else {
            status = "Unable to load the selected image."
            return
        }

        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]

        do {
            let handler = VNImageRequestHandler(data: data, options: [:])
            try handler.perform([request])

            guard let text = request.results?
                .compactMap(\.payloadStringValue)
                .first else {
                status = "No QR code found in this image."
                return
            }

            importCode(text)
        } catch {
            status = "Unable to read a QR code from this image."
        }
    }

    private func importCode(_ code: String) {
        do {
            guard let payload = LevelDeepLink.code(from: code) else {
                status = "This is not a Push N' Move QR code."
                return
            }

            let decoded = try LevelShareCodec.decode(payload)

            guard let saved = library.importShared(decoded) else {
                status = "This level could not be saved."
                return
            }

            onImported(saved)
        } catch LevelShareError.unsupportedVersion {
            status = "This QR code uses a newer level format."
        } catch {
            status = "This isn't a valid Push N' Move code, or it was damaged."
        }
    }
}
