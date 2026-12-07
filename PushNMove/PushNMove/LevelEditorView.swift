import SwiftUI
import UIKit

struct LevelEditorView: View {
    @Binding var draft: LevelEditorDraft
    let library: CustomLevelLibrary
    let onPlaytest: (LevelEditorDraft) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var selectedBrush: EditorBrush = .blue
    @State private var paintColor: EditorBrush = .blue
    @State private var customColor = Color(red: 0.82, green: 0.18, blue: 0.45)
    @State private var changeHistory = EditorChangeHistory()
    @State private var strokeBrush: EditorBrush?
    @State private var lastStrokeCell: GridCellPosition?
    @State private var zoom: CGFloat = 1.0

    @State private var showingSaveAlert = false
    @State private var showingLoadSheet = false
    @State private var levelName = "My Level"
    @State private var notice: String?
    @State private var solvabilityModel = PuzzleSolvabilityViewModel()
    @State private var selectionMode: EditorSelectionMode?
    @State private var selectionStart: GridCellPosition?
    @State private var selection = EditorRegionSelection.empty
    @State private var clipboard: EditorClipboardPayload?

    private let cellGap: CGFloat = 3

    private var cellSize: CGFloat {
        let fitWidth = 320.0 / CGFloat(draft.level.width)
        let fitHeight = 270.0 / CGFloat(draft.level.height)
        let base = max(17, min(46, min(fitWidth, fitHeight)))
        return base * zoom
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Wall")
                                .font(.headline)

                            Spacer()

                            Button {
                                undoEdit()
                            } label: {
                                Label("Undo", systemImage: "arrow.uturn.backward")
                            }
                            .disabled(!changeHistory.canUndo)

                            Button {
                                redoEdit()
                            } label: {
                                Label("Redo", systemImage: "arrow.uturn.forward")
                            }
                            .disabled(!changeHistory.canRedo)
                        }
                        .font(.caption)

                        HStack(spacing: 12) {
                            Stepper(
                                "Width: \(draft.level.width)",
                                onIncrement: {
                                    resize(width: draft.level.width + 1, height: draft.level.height)
                                },
                                onDecrement: {
                                    resize(width: draft.level.width - 1, height: draft.level.height)
                                }
                            )

                            Stepper(
                                "Height: \(draft.level.height)",
                                onIncrement: {
                                    resize(width: draft.level.width, height: draft.level.height + 1)
                                },
                                onDecrement: {
                                    resize(width: draft.level.width, height: draft.level.height - 1)
                                }
                            )
                        }
                        .font(.caption)

                        HStack(spacing: 8) {
                            Text("Zoom")
                                .font(.caption)

                            Slider(value: $zoom, in: 0.75...1.8, step: 0.05)
                                .accessibilityLabel("Canvas zoom")

                            Button("Fit") {
                                zoom = 1.0
                            }
                            .font(.caption)
                        }

                        ScrollView([.horizontal, .vertical]) {
                            editorCanvas
                        }
                        .scrollDisabled(selectedBrush != .hand)
                        .frame(width: 340, height: 285)
                        .background(
                            Color.gray.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 10)
                        )

                        Text("Start: column \(draft.level.width / 2 + 1), on the floor")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Goal: column \(draft.goalColumn + 1), at the top")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let notice {
                            Text(notice)
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                    }
                    .frame(width: 355)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Brush")
                            .font(.headline)

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible()),
                                GridItem(.flexible())
                            ],
                            spacing: 8
                        ) {
                            ForEach(EditorBrush.allCases) { brush in
                                Button {
                                    selectedBrush = brush
                                    if brush.colorIndex != nil {
                                        paintColor = brush
                                    }
                                    notice = nil
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(color(for: brush))
                                            .frame(width: 14, height: 14)

                                        Text(brush.title)
                                            .font(.caption)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(
                                        selectedBrush == brush
                                            ? Color.blue.opacity(0.22)
                                            : Color.gray.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 8)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                selectedBrush == brush
                                                    ? Color.blue
                                                    : Color.clear,
                                                lineWidth: 2
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(
                                    selectedBrush == brush ? .isSelected : []
                                )
                            }
                        }

                        GroupBox("Advanced tools") {
                            VStack(alignment: .leading, spacing: 8) {
                                Picker("Selection", selection: $selectionMode) {
                                    Text("Draw").tag(EditorSelectionMode?.none)
                                    ForEach(EditorSelectionMode.allCases, id: \.self) { mode in
                                        Text(mode.rawValue).tag(EditorSelectionMode?.some(mode))
                                    }
                                }
                                .pickerStyle(.menu)
                                HStack {
                                    Button("Select board") {
                                        selection = EditorRegionSelection.make(
                                            mode: .wholePuzzle,
                                            start: GridCellPosition(x: 0, y: 0),
                                            end: GridCellPosition(x: draft.level.width - 1, y: draft.level.height - 1),
                                            in: draft.level
                                        )
                                        selectionMode = .wholePuzzle
                                        notice = "Entire puzzle selected."
                                    }
                                    Button("Copy") {
                                        clipboard = AdvancedEditorTools.copy(selection: selection, from: draft.level)
                                        notice = clipboard == nil ? "Select artwork first." : "Selection copied."
                                    }
                                    .disabled(selection.isEmpty)
                                }
                                HStack {
                                    Button("Flip H") { applyTransform(.horizontalFlip) }
                                    Button("Flip V") { applyTransform(.verticalFlip) }
                                    Button("Rotate") { applyTransform(.rotateClockwise) }
                                }
                                HStack {
                                    Button("Paste") {
                                        guard let clipboard else {
                                            notice = "Copy artwork before pasting."
                                            return
                                        }
                                        changeHistory.beginStroke(current: draft)
                                        let pasted = draft.paste(clipboard, at: GridCellPosition(x: 0, y: 0))
                                        changeHistory.endStroke(current: draft)
                                        notice = pasted
                                            ? "Artwork pasted as one edit."
                                            : "The pasted artwork does not fit."
                                    }
                                    .disabled(clipboard == nil)
                                    Button("Clear selection") {
                                        selection = .empty
                                        selectionMode = nil
                                    }
                                }
                            }
                        }
                        .font(.caption)

                        Text("Drag to paint. Select a mode to drag-select artwork, then transform or copy it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ColorPicker("Custom RGB color", selection: $customColor, supportsOpacity: false)
                            .onChange(of: customColor) { _, _ in
                                paintColor = .custom
                                selectedBrush = .custom
                            }
                        Text("Custom colors are stored in this level's palette and remain distinct for connected-group gameplay.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        if selectedBrush == .bucket {
                            Text("Fill color: \(paintColor.title)")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        }

                        if !draft.canPlaytest {
                            Text("Add at least one lower block before saving or playtesting.")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }

                        PuzzleSolvabilityPanel(
                            draft: draft,
                            model: solvabilityModel
                        )

                        IntelligentPuzzleEditingView(original: draft) { proposed in
                            changeHistory.beginStroke(current: draft)
                            draft = proposed
                            changeHistory.endStroke(current: draft)
                            solvabilityModel.invalidate()
                            notice = "Smart edit accepted. Use Undo to restore the original draft."
                        }
                    }
                    .frame(maxWidth: 300)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .navigationTitle("Level Editor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }

                    Button("Load") {
                        showingLoadSheet = true
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Save") {
                        showingSaveAlert = true
                    }
                    .disabled(!draft.canPlaytest)

                    Button("Playtest") {
                        onPlaytest(draft)
                    }
                    .disabled(!draft.canPlaytest)
                }
            }
        }
        .alert("Save Custom Level", isPresented: $showingSaveAlert) {
            TextField("Level name", text: $levelName)

            Button("Save") {
                if library.save(named: levelName, draft: draft) != nil {
                    notice = "Saved to this device."
                } else {
                    notice = "Enter a level name (60 characters or fewer)."
                }
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can reopen saved levels from My Levels.")
        }
        .sheet(isPresented: $showingLoadSheet) {
            SavedLevelsView(
                library: library,
                actionLabel: "Load"
            ) { saved in
                draft = saved.makeDraft()
                levelName = saved.name
                notice = "Loaded \(saved.name)."
                changeHistory.clear()
                zoom = 1.0
                strokeBrush = nil
                lastStrokeCell = nil
                showingLoadSheet = false
            }
        }
        .onChange(of: draft) { _, _ in
            solvabilityModel.invalidate()
        }
    }

    @ViewBuilder
    private var editorCanvas: some View {
        if selectedBrush == .hand {
            gridContent
                .accessibilityLabel("Scrollable puzzle wall")
        } else if selectionMode != nil {
            gridContent
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            select(at: gesture.location)
                        }
                        .onEnded { _ in selectionStart = nil }
                )
                .accessibilityLabel("Selectable puzzle wall")
        } else {
            gridContent
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            touch(at: gesture.location)
                        }
                        .onEnded { _ in
                            finishStroke()
                        }
                )
                .accessibilityLabel("Editable puzzle wall")
        }
    }

    private var gridContent: some View {
        VStack(spacing: cellGap) {
            ForEach(0..<draft.level.height, id: \.self) { y in
                HStack(spacing: cellGap) {
                    ForEach(0..<draft.level.width, id: \.self) { x in
                        cellView(x: x, y: y)
                    }
                }
            }
        }
        .frame(
            width: CGFloat(draft.level.width) * cellSize
                + CGFloat(draft.level.width - 1) * cellGap,
            height: CGFloat(draft.level.height) * cellSize
                + CGFloat(draft.level.height - 1) * cellGap
        )
        .contentShape(Rectangle())
    }

    private func cellView(x: Int, y: Int) -> some View {
        let cell = draft.level.cell(x: x, y: y)
        let occupied = cell?.isOccupied == true

        return ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(color(for: cell))
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(
                            occupied ? Color.black : Color.gray,
                            lineWidth: occupied ? 2 : 1.5
                        )
                )

            if y == 0 && x == draft.goalColumn {
                Image(systemName: "flag.fill")
                    .foregroundStyle(.mint)
                    .shadow(color: .black, radius: 2)
            }
            if selection.cells.contains(GridCellPosition(x: x, y: y)) {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(.blue, lineWidth: 3)
            }
        }
        .frame(width: cellSize, height: cellSize)
        .accessibilityLabel(
            "Column \(x + 1), row \(y + 1), " +
            (occupied ? "occupied" : "empty") +
            (y == 0 && x == draft.goalColumn ? ", goal" : "")
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            changeHistory.beginStroke(current: draft)
            apply(selectedBrush, at: GridCellPosition(x: x, y: y))
            changeHistory.endStroke(current: draft)
        }
    }

    private func cell(at point: CGPoint) -> GridCellPosition? {
        let stride = cellSize + cellGap
        let width = CGFloat(draft.level.width) * cellSize
            + CGFloat(draft.level.width - 1) * cellGap
        let height = CGFloat(draft.level.height) * cellSize
            + CGFloat(draft.level.height - 1) * cellGap

        guard point.x >= 0, point.y >= 0,
              point.x < width, point.y < height else {
            return nil
        }

        let x = Int(point.x / stride)
        let y = Int(point.y / stride)

        guard x < draft.level.width, y < draft.level.height,
              point.x - CGFloat(x) * stride <= cellSize,
              point.y - CGFloat(y) * stride <= cellSize else {
            return nil
        }

        return GridCellPosition(x: x, y: y)
    }

    private func select(at location: CGPoint) {
        guard let position = cell(at: location), let mode = selectionMode else { return }
        if selectionStart == nil { selectionStart = position }
        selection = EditorRegionSelection.make(
            mode: mode,
            start: selectionStart ?? position,
            end: position,
            in: draft.level
        )
    }

    private func applyTransform(_ operation: EditorTransform) {
        guard !selection.isEmpty else {
            notice = "Select artwork before transforming."
            return
        }
        changeHistory.beginStroke(current: draft)
        switch draft.applyAdvancedTransform(selection, operation: operation) {
        case .success:
            changeHistory.endStroke(current: draft)
            solvabilityModel.invalidate()
            notice = "Transformation applied as one edit."
        case .failure(let error):
            changeHistory.endStroke(current: draft)
            notice = error == .outOfBounds ? "That transformation does not fit on the board." : "The selection could not be transformed."
        }
    }

    private func touch(at location: CGPoint) {
        if strokeBrush == nil {
            strokeBrush = selectedBrush
            changeHistory.beginStroke(current: draft)
        }

        guard let position = cell(at: location),
              let brush = strokeBrush else {
            return
        }

        if position == lastStrokeCell {
            return
        }

        if brush.supportsDragging, let previous = lastStrokeCell {
            for point in intermediateCells(from: previous, to: position) {
                apply(brush, at: point)
            }
        } else if lastStrokeCell == nil {
            apply(brush, at: position)
        }

        lastStrokeCell = position
    }

    private func intermediateCells(
        from start: GridCellPosition,
        to end: GridCellPosition
    ) -> [GridCellPosition] {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let steps = max(abs(dx), abs(dy))

        guard steps > 0 else { return [end] }

        return (1...steps).map { step in
            let t = Double(step) / Double(steps)
            return GridCellPosition(
                x: start.x + Int((Double(dx) * t).rounded()),
                y: start.y + Int((Double(dy) * t).rounded())
            )
        }
    }

    private func apply(_ brush: EditorBrush, at position: GridCellPosition) {
        switch brush {
        case .bucket:
            if paintColor == .custom {
                draft.fill(color: levelColor(from: customColor), x: position.x, y: position.y)
            } else if let color = paintColor.colorIndex {
                draft.fill(
                    colorIndex: color,
                    x: position.x,
                    y: position.y
                )
            }

        case .eyedropper:
            if let cell = draft.level.cell(x: position.x, y: position.y), cell.isOccupied,
               Int(cell.colorIndex) >= 5 {
                let sampled = LevelColorPalette.color(at: cell.colorIndex, in: draft.level.palette)
                customColor = Color(red: sampled.rgb.red, green: sampled.rgb.green, blue: sampled.rgb.blue)
                selectedBrush = .custom
                paintColor = .custom
                return
            }
            if let sampled = draft.sampleBrush(
                x: position.x,
                y: position.y
            ) {
                selectedBrush = sampled
                if sampled.colorIndex != nil {
                    paintColor = sampled
                }
            }

        default:
            if brush == .custom {
                draft.apply(color: levelColor(from: customColor), x: position.x, y: position.y)
            } else {
                draft.apply(brush, x: position.x, y: position.y)
            }
        }

        notice = nil
    }

    private func finishStroke() {
        changeHistory.endStroke(current: draft)
        strokeBrush = nil
        lastStrokeCell = nil
    }

    private func resize(width: Int, height: Int) {
        changeHistory.beginStroke(current: draft)
        let changed = draft.resize(width: width, height: height)
        changeHistory.endStroke(current: draft)
        if changed {
            notice = nil
        }
    }

    private func undoEdit() {
        if let previous = changeHistory.undo(current: draft) {
            draft = previous
        }
        notice = nil
    }

    private func redoEdit() {
        if let next = changeHistory.redo(current: draft) {
            draft = next
        }
        notice = nil
    }

    private func color(for cell: LevelCell?) -> Color {
        guard let cell, cell.isOccupied else {
            return Color.gray.opacity(0.22)
        }

        let color = LevelColorPalette.color(at: cell.colorIndex, in: draft.level.palette)
        return Color(red: color.rgb.red, green: color.rgb.green, blue: color.rgb.blue)
    }

    private func color(for brush: EditorBrush) -> Color {
        switch brush {
        case .red: return .red
        case .blue: return .blue
        case .green: return .green
        case .yellow: return .yellow
        case .gray: return .gray
        case .erase: return .black
        case .goal: return .mint
        case .bucket: return color(for: paintColor)
        case .eyedropper: return .purple
        case .hand: return .gray
        case .custom: return customColor
        }
    }

    private func levelColor(from color: Color) -> LevelColor {
        let uiColor = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return LevelColor(red: UInt8((red * 255).rounded()), green: UInt8((green * 255).rounded()), blue: UInt8((blue * 255).rounded()))
    }
}
