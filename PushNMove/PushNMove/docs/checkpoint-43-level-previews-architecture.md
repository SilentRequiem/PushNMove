# CP43: Level Previews and Difficulty

`LevelPreviewMetadata` is derived from actual level cells, palette entries, connected visual regions, gadget arrays, and the existing AI-06 difficulty estimate. `LevelThumbnailView` renders the real RGB grid through SwiftUI Canvas and exposes a concise accessibility summary. `LevelPreviewCache` is keyed by a caller-provided content fingerprint so callers can invalidate changed levels without rerendering every list row.

Unanalyzed and unsupported levels remain `Unrated`/`Not analyzed`; no solution or completion data is invented.
