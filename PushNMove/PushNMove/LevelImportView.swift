import AVFoundation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers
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
    let initialFileData: Data?
    let onImported: (SavedCustomLevel) -> Void

    init(
        library: CustomLevelLibrary,
        initialCode: String = "",
        initialFileData: Data? = nil,
        onImported: @escaping (SavedCustomLevel) -> Void
    ) {
        self.library = library
        self.initialCode = initialCode
        self.initialFileData = initialFileData
        self.onImported = onImported
    }

    @Environment(\.dismiss) private var dismiss

    @State private var inputCode = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var showingFileImporter = false
    @State private var pendingFile: SavedCustomLevel?
    @State private var status = "Choose a .pnm file, scan a QR, or paste a sharing code."

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 45))
                        .foregroundStyle(.blue)
                        .accessibilityHidden(true)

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

                    VStack(spacing: 10) {
                        Button {
                            showingFileImporter = true
                        } label: {
                            Label("Choose .pnm File", systemImage: "doc.badge.plus")
                        }
                        .buttonStyle(.borderedProminent)

                        if let pendingFile {
                            Text("Ready: \(pendingFile.name) (\(pendingFile.level.width) × \(pendingFile.level.height))")
                                .font(.subheadline)

                            Button("Import This File") {
                                importPreparedFile()
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityLabel("Import \(pendingFile.name)")
                        }
                    }

                    TextField("Paste a PNM1 sharing code", text: $inputCode)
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
            .navigationTitle("Import Level")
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
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.pushNMoveLevel]
        ) { result in
            importSelectedFile(result)
        }
        .onAppear {
            inputCode = initialCode
            if let initialFileData {
                prepareFile(initialFileData)
            } else if !initialCode.isEmpty {
                status = "Shared level link received. Tap Import Code to save it."
            }
        }
        .onChange(of: initialCode) { _, newCode in
            inputCode = newCode
        }
        .onChange(of: initialFileData) { _, newData in
            if let newData {
                prepareFile(newData)
            }
        }
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }

            Task {
                await scanPhoto(item)
            }
        }
    }

    private func importSelectedFile(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let level = try LevelFileCodec.read(from: url)
                pendingFile = level
                status = "Review the level below, then tap Import This File."
            } catch let error as LevelFileError {
                pendingFile = nil
                status = error.message
            } catch {
                pendingFile = nil
                status = "Unable to read this file from Files."
            }

        case .failure:
            status = "No level file was imported."
        }
    }

    private func prepareFile(_ data: Data) {
        do {
            pendingFile = try LevelFileCodec.decode(data)
            status = "Level file received. Tap Import This File to save it."
        } catch let error as LevelFileError {
            pendingFile = nil
            status = error.message
        } catch {
            pendingFile = nil
            status = "Unable to read the shared level file."
        }
    }

    private func importPreparedFile() {
        guard let pendingFile else {
            return
        }

        guard let imported = library.importShared(pendingFile) else {
            status = "This level could not be saved."
            return
        }

        self.pendingFile = nil
        onImported(imported)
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
