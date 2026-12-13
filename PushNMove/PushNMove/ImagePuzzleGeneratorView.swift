import Observation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// "Create from a Photo": finds the subject on this device, turns it into
/// pixel art with colors taken from the photo, then builds a puzzle whose
/// solution has been replayed with the game rules.
@MainActor @Observable
final class ImagePuzzleGeneratorModel {
    var settings = ArtworkConversionSettings()
    var constructionEffort: ConstructionEffort = .quick
    var preservation: ArtworkPreservationPreference = .balanced
    var variation = 0
    var source: ImagePixelBuffer?
    var puzzle: GeneratedPicturePuzzle?
    var isProcessing = false
    var errorMessage: String?
    var status = "Choose a photo to begin."

    private var subjectMask: [Float]?
    private var requestID = UUID()
    private var task: Task<Void, Never>?
    private var startedAt = Date()

    func usePreparedFixture(_ fixture: ImagePixelBuffer) {
        cancel()
        source = fixture
        subjectMask = nil
        errorMessage = nil
        variation = 0
        generate()
    }

    func usePreparedPhoto(_ fixture: PuzzleDemoFixtures.PhotographicFixture) {
        guard let image = UIImage(named: fixture.assetName),
              let data = image.jpegData(compressionQuality: 0.92) else {
            errorMessage = "The bundled photo could not be loaded."
            return
        }
        importImage(data: data)
    }

    func importImage(data: Data) {
        cancel()
        let id = UUID()
        requestID = id
        isProcessing = true
        errorMessage = nil
        startedAt = Date()
        status = "Receiving image…"
        print("[PhotoGeneration] stage=Receiving image elapsed=0.00s")
        task = Task {
            do {
                status = "Converting artwork…"
                print("[PhotoGeneration] stage=Converting artwork elapsed=\(String(format: "%.2f", Date().timeIntervalSince(startedAt)))s")
                let decoded = try await Task.detached {
                    try ImagePuzzleImageProcessor().decode(data)
                }.value
                // The subject mask is optional: without it the converter
                // falls back to separating the subject from the border color.
                let mask = try? await Task.detached {
                    try ImagePuzzleImageProcessor().subjectMask(for: decoded)
                }.value
                guard requestID == id, !Task.isCancelled else {
                    if requestID == id { isProcessing = false }
                    return
                }
                source = decoded
                subjectMask = mask
                variation = 0
                isProcessing = false
                generate()
            } catch is CancellationError {
                isProcessing = false
            } catch {
                guard requestID == id else { return }
                isProcessing = false
                errorMessage = error.localizedDescription
                status = "That image could not be opened."
            }
        }
    }

    func generate() {
        guard let source else { return }
        task?.cancel()
        let id = UUID()
        requestID = id
        let settings = settings
        let mask = subjectMask
        let variation = variation
        var builderOptions = PlayablePuzzleBuilder.Options()
        builderOptions.effort = constructionEffort
        builderOptions.preservation = preservation
        isProcessing = true
        status = "Constructing puzzle…"
        print("[PhotoGeneration] stage=Constructing puzzle elapsed=\(Date().timeIntervalSince(startedAt))s")
        task = Task {
            let made = await Task.detached {
                GeneratedPicturePuzzle.make(from: source, subjectMask: mask, settings: settings, variation: variation, builderOptions: builderOptions)
            }.value
            guard requestID == id, !Task.isCancelled else {
                if requestID == id { isProcessing = false }
                return
            }
            status = preservation == .artworkOnly ? "Preparing preview…" : "Verifying solvability…"
            print("[PhotoGeneration] stage=Preparing preview elapsed=\(Date().timeIntervalSince(startedAt))s")
            puzzle = made
            isProcessing = false
            status = mask == nil
                ? "Subject found by comparing against the photo’s edges."
                : "Subject found on this device."
        }
    }

    func anotherLayout() {
        variation += 1
        generate()
    }

    func failImport(_ message: String) {
        task?.cancel()
        task = nil
        requestID = UUID()
        isProcessing = false
        errorMessage = message
        status = "Photo Library transfer failed."
        print("[PhotoGeneration] stage=Receiving image failed: \\(message)")
    }

    func cancel() {
        task?.cancel()
        task = nil
        requestID = UUID()
        isProcessing = false
    }
}

struct ImagePuzzleGeneratorView: View {
    let onOpenInEditor: (LevelEditorDraft) -> Void
    let onPlay: (LevelEditorDraft) -> Void

    init(_ onOpenInEditor: @escaping (LevelEditorDraft) -> Void, onPlay: @escaping (LevelEditorDraft) -> Void = { _ in }) {
        self.onOpenInEditor = onOpenInEditor
        self.onPlay = onPlay
    }

    @Environment(\.dismiss) private var dismiss
    @State private var model = ImagePuzzleGeneratorModel()
    @State private var photoItem: PhotosPickerItem?
    @State private var showingFileImporter = false
    @State private var showingCamera = false
    @State private var photoTransferTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    acquisitionSection
                    if model.source == nil, model.isProcessing || model.errorMessage != nil {
                        statusSection
                    }
                    if let source = model.source {
                        sourcePreview(source)
                        settingsSection
                        statusSection
                        if let puzzle = model.puzzle {
                            GeneratedPuzzleResultView(
                                title: "Your Puzzle",
                                puzzle: puzzle,
                                onAnotherLayout: { model.anotherLayout() },
                                onPlay: { onPlay(puzzle.draft); dismiss() },
                                onEdit: { onOpenInEditor(puzzle.draft) }
                            )
                            .disabled(model.isProcessing)
                        }
                    }
                }
                .padding()
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(PushNMovePalette.background.ignoresSafeArea())
            .navigationTitle("Create from a Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { model.cancel(); dismiss() }
                }
            }
        }
        .sheet(isPresented: $showingCamera) {
            CameraImagePicker { data in
                showingCamera = false
                model.importImage(data: data)
            }
        }
        .fileImporter(isPresented: $showingFileImporter, allowedContentTypes: [.image]) { selection in
            do {
                let url = try selection.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                model.importImage(data: try Data(contentsOf: url, options: .mappedIfSafe))
            } catch { model.errorMessage = error.localizedDescription }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            photoTransferTask?.cancel()
            photoTransferTask = Task { @MainActor in
                do {
                    model.isProcessing = true
                    model.errorMessage = nil
                    model.status = "Receiving image from Photos…"
                    print("[PhotoGeneration] stage=Receiving image from Photos")
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        throw ImagePuzzleImageError.invalidData
                    }
                    try Task.checkCancellation()
                    model.importImage(data: data)
                } catch is CancellationError {
                    model.cancel()
                } catch {
                    model.failImport("Photos could not provide the selected image: \(error.localizedDescription)")
                }
            }
        }
        .onDisappear {
            photoTransferTask?.cancel()
            photoTransferTask = nil
            model.cancel()
        }
    }

    private var acquisitionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                acquisitionButtons
            }
            Text("Works best with one clear subject. Everything happens on this device and the photo is not saved.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var acquisitionButtons: some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            Label("Photo Library", systemImage: "photo.on.rectangle")
        }
        .buttonStyle(.borderedProminent)
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            Button { showingCamera = true } label: { Label("Camera", systemImage: "camera") }
                .buttonStyle(.bordered)
        }
        Button { showingFileImporter = true } label: { Label("Files", systemImage: "folder") }
            .buttonStyle(.bordered)
        Menu {
            ForEach(PuzzleDemoFixtures.photographic) { fixture in
                if UIImage(named: fixture.assetName) != nil {
                    Button(fixture.name) { model.usePreparedPhoto(fixture) }
                }
            }
            ForEach(Array(PuzzleDemoFixtures.all.enumerated()), id: \.offset) { _, fixture in
                Button(fixture.name) { model.usePreparedFixture(fixture.image) }
            }
        } label: {
            Label("Samples", systemImage: "photo.stack")
        }
        .buttonStyle(.bordered)
    }

    private func sourcePreview(_ source: ImagePixelBuffer) -> some View {
        HStack {
            PixelBufferPreview(buffer: source)
                .frame(height: 90)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            Spacer()
        }
        .accessibilityLabel("Chosen photo")
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Stepper("Size: \(model.settings.longSide) blocks", value: $model.settings.longSide, in: 6...16)
            Stepper("Colors: \(model.settings.maximumColors)", value: $model.settings.maximumColors, in: 2...6)
            Toggle("Remove background", isOn: $model.settings.removeBackground)
            if model.preservation != .artworkOnly {
                Picker("Construction effort", selection: $model.constructionEffort) {
                    ForEach(ConstructionEffort.allCases, id: \.self) { effort in Text(effort.title).tag(effort) }
                }
            }
            Picker("Construction approach", selection: $model.preservation) {
                Text("Preserve Artwork").tag(ArtworkPreservationPreference.preserveArtwork)
                Text("Automatic / Prioritize Playability").tag(ArtworkPreservationPreference.prioritizeGameplay)
                Text("Artwork Only (Manual Construction)").tag(ArtworkPreservationPreference.artworkOnly)
            }
        }
        .onChange(of: model.settings) { _, _ in
            model.variation = 0
            model.generate()
        }
        .onChange(of: model.constructionEffort) { _, _ in model.generate() }
        .onChange(of: model.preservation) { _, _ in model.generate() }
        .padding()
        .pnmCard()
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.isProcessing { ProgressView(model.status) }
            else { Text(model.status).font(.caption).foregroundStyle(.secondary) }
            if let error = model.errorMessage {
                Text(error).foregroundStyle(.red).accessibilityLabel("Error: \(error)")
            }
        }
    }
}

private struct PixelBufferPreview: View {
    let buffer: ImagePixelBuffer
    var body: some View {
        Canvas { context, size in
            let stride = max(1, max(buffer.width, buffer.height) / 128)
            let columns = Int(ceil(Double(buffer.width) / Double(stride)))
            let rows = Int(ceil(Double(buffer.height) / Double(stride)))
            let sx = size.width / CGFloat(columns)
            let sy = size.height / CGFloat(rows)
            for row in 0..<rows { for column in 0..<columns {
                let x = min(buffer.width - 1, column * stride)
                let y = min(buffer.height - 1, row * stride)
                let p = buffer[x, y]
                context.fill(Path(CGRect(x: CGFloat(column) * sx, y: CGFloat(row) * sy, width: sx + 0.5, height: sy + 0.5)), with: .color(Color(red: Double(p.red)/255, green: Double(p.green)/255, blue: Double(p.blue)/255, opacity: Double(p.alpha)/255)))
            }}
        }.aspectRatio(CGFloat(buffer.width) / CGFloat(buffer.height), contentMode: .fit)
    }
}

private struct CameraImagePicker: UIViewControllerRepresentable {
    let onImage: (Data) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (Data) -> Void

        init(onImage: @escaping (Data) -> Void) { self.onImage = onImage }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.92) {
                onImage(data)
            }
        }
    }
}

struct GeneratedPuzzlePreview: View {
    let draft: LevelEditorDraft
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.92)))
            let cell = min(size.width / CGFloat(draft.level.width), size.height / CGFloat(draft.level.height))
            let ox = (size.width - cell * CGFloat(draft.level.width)) / 2
            let oy = (size.height - cell * CGFloat(draft.level.height)) / 2
            for y in 0..<draft.level.height { for x in 0..<draft.level.width {
                let rect = CGRect(x: ox + CGFloat(x) * cell, y: oy + CGFloat(y) * cell, width: cell - 1, height: cell - 1)
                if let block = draft.level.cell(x: x, y: y), block.isOccupied {
                    let p = LevelColorPalette.color(at: block.colorIndex, in: draft.level.palette)
                    context.fill(Path(rect), with: .color(Color(red: Double(p.red)/255, green: Double(p.green)/255, blue: Double(p.blue)/255)))
                } else { context.stroke(Path(rect), with: .color(.secondary.opacity(0.15))) }
            }}
            let goalX = ox + (CGFloat(draft.goalColumn) + 0.5) * cell
            let goalY = oy + (CGFloat(draft.goalRow) + 0.5) * cell
            context.fill(Path(ellipseIn: CGRect(x: goalX - 5, y: goalY - 5, width: 10, height: 10)), with: .color(.white))
        }
        .accessibilityLabel("Generated puzzle grid, goal in column \(draft.goalColumn + 1), row \(draft.goalRow + 1)")
    }
}
