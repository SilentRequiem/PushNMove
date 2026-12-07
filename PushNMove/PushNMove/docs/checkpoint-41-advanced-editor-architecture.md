# CP41: Advanced Editor Tools

`AdvancedEditorTools` keeps selection, clipboard payloads, bounded transforms, symmetry, and integer-grid line rasterization independent of SwiftUI. Selection is non-mutating; accepted operations return a new level so the existing editor history can record one transaction. Cells preserve pull depth, group identifiers, and palette indices. Gadget-aware transforms remain conservative: callers must validate gadget metadata before accepting a transform.
