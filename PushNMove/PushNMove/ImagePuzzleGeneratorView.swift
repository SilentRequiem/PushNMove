import Observation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

@MainActor @Observable
final class ImagePuzzleGeneratorModel {
    var settings = ImagePuzzleSettings()
    var generationMode: ImageGenerationMode = .smart
    var source: ImagePixelBuffer?
    var result: ImagePuzzleGenerationResult?
    var analysis: ImageAnalysisResult = .unavailable
    var selectedConcept: RecognizedImageConcept?
    var variationSeed: UInt64 = 1
    var isProcessing = false
    var errorMessage: String?
    var progressMessage = "Select a local image to begin."

    private var cachedForegroundMask: [UInt8]?
    private var maskAttempted = false
    private var requestID = UUID()
    private var task: Task<Void, Never>?

    init() {
        settings.gridWidth = 12
        settings.gridHeight = 12
    }

    func usePreparedFixture(_ fixture: ImagePixelBuffer) {
        cancel(keepProgress: true)
        source = fixture
        cachedForegroundMask = nil
        maskAttempted = false
        errorMessage = nil
        progressMessage = "Prepared demo image ready."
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
        progressMessage = "Preparing image…"
        task = Task {
            do {
                let decoded = try await Task.detached {
                    try ImagePuzzleImageProcessor().decode(data)
                }.value
                guard requestID == id, !Task.isCancelled else { return }
                source = decoded
                cachedForegroundMask = nil
                maskAttempted = false
                progressMessage = "Image ready. Analyzing on this device…"
                isProcessing = false
                analyze()
            } catch is CancellationError {
                isProcessing = false
            } catch {
                guard requestID == id else { return }
                isProcessing = false
                errorMessage = error.localizedDescription
                progressMessage = "Image import failed."
            }
        }
    }

    func analyze() {
        guard let source else { return }
        let id = UUID()
        requestID = id
        task?.cancel()
        isProcessing = true
        progressMessage = "Recognizing supported concepts…"
        task = Task {
            let value = try? await Task.detached { try SemanticImageAnalyzer().analyze(source) }.value
            guard requestID == id, !Task.isCancelled else { return }
            analysis = value ?? .unavailable
            if selectedConcept == nil { selectedConcept = analysis.primarySubjectCandidates.first }
            isProcessing = false
            progressMessage = analysis.method == .unavailable ? "No supported concept was recognized." : "Vision analysis complete."
            if generationMode == .smart, selectedConcept != nil { generate() }
        }
    }

    func generate() {
        guard let source else { return }
        cancel(keepProgress: true)
        let id = UUID()
        requestID = id
        let requestedSettings = settings.validated()
        isProcessing = true
        errorMessage = nil
        progressMessage = "Generating puzzle…"
        task = Task {
            var mask = cachedForegroundMask
            var attemptedMask = maskAttempted
            if requestedSettings.backgroundMode == .automatic && !attemptedMask {
                attemptedMask = true
                progressMessage = "Finding the foreground on this device…"
                mask = try? await Task.detached { try ImagePuzzleImageProcessor().foregroundMask(for: source) }.value
            }
            let generated: ImagePuzzleGenerationResult
            if generationMode == .smart, let concept = selectedConcept {
                let seed = self.variationSeed
                generated = await Task.detached {
                    SemanticPuzzleGenerator().generate(concept: concept, source: source, settings: requestedSettings, variationSeed: seed)
                }.value
            } else {
                generated = await Task.detached {
                    ImagePuzzleGenerator().generate(from: source, settings: requestedSettings, foregroundMask: mask)
                }.value
            }
            guard requestID == id, !Task.isCancelled else { return }
            cachedForegroundMask = mask
            maskAttempted = attemptedMask
            result = generated
            isProcessing = false
            progressMessage = generated.backgroundMethod
        }
    }

    func regenerateVariation() {
        variationSeed &+= 1
        generate()
    }

    func cancel(keepProgress: Bool = false) {
        task?.cancel()
        task = nil
        requestID = UUID()
        isProcessing = false
        if !keepProgress { progressMessage = "Generation cancelled." }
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
    @State private var solvabilityModel = PuzzleSolvabilityViewModel()
    @State private var improvementModel = PuzzleImprovementViewModel()
    @State private var workingDraft: LevelEditorDraft?
    @State private var photoItem: PhotosPickerItem?
    @State private var showingFileImporter = false
    @State private var showingCamera = false
    @State private var manualConceptText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    acquisitionSection
                    if let source = model.source {
                        semanticSection
                        previews(source: source)
                        settingsSection
                        statusSection
                        if let draft = workingDraft ?? model.result?.draft {
                            PuzzleSolvabilityPanel(
                                draft: draft,
                                model: solvabilityModel
                            )
                            PuzzleImprovementPanel(
                                original: draft,
                                model: improvementModel,
                                onAccept: { improved in
                                    workingDraft = improved
                                    solvabilityModel.invalidate()
                                    improvementModel.invalidate()
                                },
                                onPlay: onPlay
                            )
                        }
                    }
                }
                .padding()
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Create from Image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { model.cancel(); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Open in Editor") {
                        guard let draft = workingDraft ?? model.result?.draft else { return }
                        onOpenInEditor(draft)
                    }
                    .disabled(model.result == nil || model.isProcessing)
                    .accessibilityHint("Opens the generated draft for editing before saving or playtesting")
                }
            }
        }
        .interactiveDismissDisabled(model.isProcessing)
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
            Task {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        throw ImagePuzzleImageError.invalidData
                    }
                    model.importImage(data: data)
                } catch { model.errorMessage = error.localizedDescription }
            }
        }
        .onChange(of: model.result?.draft) { _, _ in
            workingDraft = model.result?.draft
            solvabilityModel.invalidate()
            improvementModel.invalidate()
        }
        .onDisappear {
            model.cancel()
            solvabilityModel.cancel(markCancelled: false)
            improvementModel.cancel(markCancelled: false)
        }
    }

    private var acquisitionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Image")
                .font(.headline)
            HStack {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { showingCamera = true } label: {
                        Label("Camera", systemImage: "camera")
                    }
                    .buttonStyle(.borderedProminent)
                }
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("Photo Library", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.borderedProminent)
                Button { showingFileImporter = true } label: {
                    Label("Choose File", systemImage: "folder")
                }
                .buttonStyle(.bordered)
                Menu("Demo Images") {
                    Section("Photographs") {
                        ForEach(PuzzleDemoFixtures.photographic) { fixture in
                            Button(fixture.name) { model.usePreparedPhoto(fixture) }
                        }
                    }
                    Section("Procedural fixtures") {
                    ForEach(Array(PuzzleDemoFixtures.all.enumerated()), id: \.offset) { _, fixture in
                        Button(fixture.name) { model.usePreparedFixture(fixture.image) }
                    }
                    }
                }
                .buttonStyle(.bordered)
            }
            Text("Processing stays on this device. The original image is not saved with the level.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var semanticSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Generation Mode").font(.headline)
            Picker("Generation Mode", selection: $model.generationMode) {
                ForEach(ImageGenerationMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if model.generationMode == .smart {
                if !model.analysis.concepts.isEmpty {
                    Text("Detected concepts").font(.subheadline.bold())
                    ForEach(model.analysis.concepts.prefix(6)) { concept in
                        Button {
                            model.selectedConcept = concept
                            model.generate()
                        } label: {
                            HStack {
                                Text(concept.label)
                                Spacer()
                                Text(concept.confidence.map { "\(Int($0 * 100))%" } ?? "Unscored")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                HStack {
                    Text("Selected: \(model.selectedConcept?.label ?? "None")")
                    Spacer()
                    Button("Use foreground") {
                        model.selectedConcept = RecognizedImageConcept(label: "Foreground subject", confidence: nil, family: .landscape, source: "VNGenerateForegroundInstanceMaskRequest")
                        model.generate()
                    }
                    .disabled(model.analysis.foregroundInstances.isEmpty)
                }
                HStack {
                    TextField("Enter a concept", text: $manualConceptText)
                        .textFieldStyle(.roundedBorder)
                    Button("Use concept") {
                        let label = manualConceptText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !label.isEmpty else { return }
                        model.selectedConcept = SemanticConceptNormalizer.concept(label: label, confidence: nil, source: "User")
                        model.generate()
                    }
                    .disabled(manualConceptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Text("Smart Generation uses Vision concepts and procedural shapes; it does not synthesize or upload images.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func previews(source: ImagePixelBuffer) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) { previewPanels(source: source) }
            VStack(alignment: .leading, spacing: 16) { previewPanels(source: source) }
        }
    }

    @ViewBuilder private func previewPanels(source: ImagePixelBuffer) -> some View {
        previewPanel(title: "Processed Source") {
            PixelBufferPreview(buffer: source)
                .frame(height: 220)
                .accessibilityLabel("Processed source image preview")
        }
        previewPanel(title: "Puzzle Preview") {
            if let result = model.result {
                GeneratedPuzzlePreview(draft: workingDraft ?? result.draft)
                    .frame(height: 220)
            } else {
                ContentUnavailableView("Not Generated", systemImage: "square.grid.3x3")
                    .frame(height: 220)
            }
        }
    }

    private func previewPanel<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.bold())
            content()
                .frame(maxWidth: .infinity)
                .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
        }
        .frame(maxWidth: .infinity)
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Generation Settings").font(.headline)
            HStack {
                Stepper("Width: \(model.settings.gridWidth)", value: $model.settings.gridWidth, in: 3...16)
                Stepper("Height: \(model.settings.gridHeight)", value: $model.settings.gridHeight, in: 2...16)
            }
            HStack {
                ForEach([(8, 8), (12, 12), (16, 16)], id: \.0) { size in
                    Button("\(size.0) × \(size.1)") {
                        model.settings.gridWidth = size.0
                        model.settings.gridHeight = size.1
                    }
                    .buttonStyle(.bordered)
                }
            }
            Picker("Aspect", selection: $model.settings.aspectMode) {
                Text("Fit").tag(ImagePuzzleAspectMode.fit)
                Text("Crop").tag(ImagePuzzleAspectMode.crop)
            }.pickerStyle(.segmented)
            Stepper("Maximum colors: \(model.settings.maximumPaletteColors)", value: $model.settings.maximumPaletteColors, in: 1...5)
            Picker("Background", selection: $model.settings.backgroundMode) {
                ForEach(ImagePuzzleBackgroundMode.allCases) { Text($0.title).tag($0) }
            }
            if model.settings.backgroundMode == .selectedColor {
                ColorPicker("Background color", selection: backgroundColor)
            }
            if model.settings.backgroundMode == .selectedColor || model.settings.backgroundMode == .automatic {
                VStack(alignment: .leading) {
                    Text("Removal tolerance: \(Int(model.settings.backgroundTolerance * 100))%")
                    Slider(value: $model.settings.backgroundTolerance, in: 0...0.5)
                }
            }
            if model.settings.backgroundMode != .keep {
                VStack(alignment: .leading) {
                    Text("Occupancy threshold: \(Int(model.settings.occupancyThreshold * 100))%")
                    Slider(value: $model.settings.occupancyThreshold, in: 0.05...0.9)
                }
            }
            Toggle("Remove isolated one-cell noise", isOn: $model.settings.removesSmallRegions)
            HStack {
                Button(model.result == nil ? "Generate" : "Regenerate") { model.generate() }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.isProcessing)
                if model.isProcessing { Button("Stop") { model.cancel() }.buttonStyle(.bordered) }
                if model.generationMode == .smart, model.result != nil {
                    Button("Regenerate Variation") { model.regenerateVariation() }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.isProcessing { ProgressView(model.progressMessage) }
            else { Text(model.progressMessage).font(.caption).foregroundStyle(.secondary) }
            if let result = model.result {
                Text("\(result.draft.level.width) × \(result.draft.level.height), \(result.occupiedCellCount) occupied cells, \(result.paletteIndices.count) colors")
                    .font(.caption)
                Text(result.validation.summary)
                    .font(.caption)
                    .foregroundStyle(result.draft.canPlaytest ? .green : .orange)
            }
            if let error = model.errorMessage { Text(error).foregroundStyle(.red).accessibilityLabel("Error: \(error)") }
        }
        .accessibilityElement(children: .combine)
    }

    private var backgroundColor: Binding<Color> {
        Binding {
            let p = model.settings.backgroundColor
            return Color(red: Double(p.red) / 255, green: Double(p.green) / 255, blue: Double(p.blue) / 255)
        } set: { color in
            let ui = UIColor(color)
            var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
            ui.getRed(&r, green: &g, blue: &b, alpha: &a)
            model.settings.backgroundColor = ImagePixel(red: UInt8(r * 255), green: UInt8(g * 255), blue: UInt8(b * 255), alpha: 255)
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
            context.fill(Path(ellipseIn: CGRect(x: goalX - 5, y: max(1, oy - 2), width: 10, height: 10)), with: .color(.white))
        }
        .accessibilityLabel("Generated puzzle grid, goal in column \(draft.goalColumn + 1)")
    }
}
