import SwiftUI

struct LevelEditorView: View {
    @AppStorage(HapticOptionKey.editor) private var editorFeedback = false
    @AppStorage(HapticOptionKey.menus) private var menuFeedback = false
    @Binding var draft: LevelEditorDraft
    let library: CustomLevelLibrary
    let onPlaytest: (LevelEditorDraft) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var selectedBrush: EditorBrush = .blue
    @State private var paintColor: EditorBrush = .blue
    @State private var changeHistory = EditorChangeHistory()
    @State private var strokeBrush: EditorBrush?
    @State private var lastStrokeCell: GridCellPosition?
    @State private var editorStrokeStart = LevelEditorDraft()
    @State private var zoom: CGFloat = 1.0

    @State private var showingSaveAlert = false
    @State private var showingLoadSheet = false
    @State private var levelName = "My Level"
    @State private var authorName = "Anonymous"
    @State private var difficulty = 3
    @State private var allowsRemix = true
    @State private var notice: String?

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
                                    HapticFeedback.selection(enabled: menuFeedback)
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

                        Text("Drag to paint. Use Pan to scroll a zoomed canvas. Fill and Pick Color work as before.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if selectedBrush == .bucket {
                            Text("Fill color: \(paintColor.title)")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        }

                        Divider()
                            .padding(.top, 2)

                        Text("Level Details")
                            .font(.headline)

                        HStack(spacing: 8) {
                            Text("Author")
                                .font(.caption)
                            TextField("Creator name", text: $authorName)
                                .textFieldStyle(.roundedBorder)
                        }

                        Picker("Difficulty", selection: $difficulty) {
                            ForEach(1...5, id: \.self) { stars in
                                Text("\(stars) / 5 stars").tag(stars)
                            }
                        }
                        .pickerStyle(.menu)

                        Toggle("Allow others to remix", isOn: $allowsRemix)
                            .font(.caption)

                        Text("Difficulty is set by the creator. Remixing is a preference, not copy protection.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        if !draft.canPlaytest {
                            Text("Add at least one lower block before saving or playtesting.")
                                .font(.caption)
                                .foregroundStyle(.orange)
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
                        HapticFeedback.selection(enabled: menuFeedback)
                        dismiss()
                    }

                    Button("Load") {
                        HapticFeedback.selection(enabled: menuFeedback)
                        showingLoadSheet = true
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Save") {
                        HapticFeedback.selection(enabled: menuFeedback)
                        showingSaveAlert = true
                    }
                    .disabled(!draft.canPlaytest)

                    Button("Playtest") {
                        HapticFeedback.selection(enabled: menuFeedback)
                        onPlaytest(draft)
                    }
                    .disabled(!draft.canPlaytest)
                }
            }
        }
        .alert("Save Custom Level", isPresented: $showingSaveAlert) {
            TextField("Level name", text: $levelName)

            Button("Save") {
                if library.save(
                    named: levelName,
                    draft: draft,
                    author: authorName,
                    difficulty: difficulty,
                    allowsRemix: allowsRemix
                ) != nil {
                    notice = "Saved to this device."
                    HapticFeedback.success(enabled: editorFeedback)
                } else {
                    notice = "Check the title (1–60 characters), author (1–40 characters), and level layout."
                    HapticFeedback.warning(enabled: editorFeedback)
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
                authorName = saved.author
                difficulty = saved.difficulty
                allowsRemix = saved.allowsRemix
                notice = "Loaded \(saved.name)."
                HapticFeedback.selection(enabled: editorFeedback)
                changeHistory.clear()
                zoom = 1.0
                strokeBrush = nil
                lastStrokeCell = nil
                showingLoadSheet = false
            }
        }
    }

    @ViewBuilder
    private var editorCanvas: some View {
        if selectedBrush == .hand {
            gridContent
                .accessibilityLabel("Scrollable puzzle wall")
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

    private func touch(at location: CGPoint) {
        if strokeBrush == nil {
            strokeBrush = selectedBrush
            editorStrokeStart = draft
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
            if let color = paintColor.colorIndex {
                draft.fill(
                    colorIndex: color,
                    x: position.x,
                    y: position.y
                )
            }

        case .eyedropper:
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
            draft.apply(brush, x: position.x, y: position.y)
        }

        notice = nil
    }

    private func finishStroke() {
        let hadChange = draft != editorStrokeStart
        changeHistory.endStroke(current: draft)
        if hadChange {
            HapticFeedback.action(enabled: editorFeedback)
        }
        editorStrokeStart = draft
        strokeBrush = nil
        lastStrokeCell = nil
    }

    private func resize(width: Int, height: Int) {
        changeHistory.beginStroke(current: draft)
        let changed = draft.resize(width: width, height: height)
        changeHistory.endStroke(current: draft)
        if changed {
            notice = nil
            HapticFeedback.selection(enabled: editorFeedback)
        }
    }

    private func undoEdit() {
        if let previous = changeHistory.undo(current: draft) {
            draft = previous
            HapticFeedback.selection(enabled: editorFeedback)
        }
        notice = nil
    }

    private func redoEdit() {
        if let next = changeHistory.redo(current: draft) {
            draft = next
            HapticFeedback.selection(enabled: editorFeedback)
        }
        notice = nil
    }

    private func color(for cell: LevelCell?) -> Color {
        guard let cell, cell.isOccupied else {
            return Color.gray.opacity(0.22)
        }

        switch cell.colorIndex {
        case 1: return .red
        case 2: return .blue
        case 3: return .green
        case 4: return .yellow
        default: return .gray
        }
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
        }
    }
}
