import Foundation
import SwiftUI

#if canImport(UIKit) && canImport(ImagePlayground)
import UIKit
import ImagePlayground

struct ImagePlaygroundArtworkSheet: UIViewControllerRepresentable {
    let prompt: String
    let preferredStyle: PuzzleArtworkStylePreference
    let onImageData: (Data) -> Void
    let onCancel: () -> Void
    let onTransferFailure: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onImageData: onImageData,
            onCancel: onCancel,
            onTransferFailure: onTransferFailure
        )
    }

    @MainActor
    func makeUIViewController(context: Context) -> ImagePlaygroundViewController {
        let controller = ImagePlaygroundViewController()
        controller.concepts = [.extracted(from: prompt, title: "Puzzle artwork request")]
        controller.allowedGenerationStyles = ImagePlaygroundStyle.all
        // The native controller owns the full style picker; this preference chooses its initial style.
        switch preferredStyle {
        case .illustration, .anySupported:
            controller.selectedGenerationStyle = .illustration
        }
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: ImagePlaygroundViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: ImagePlaygroundViewController, coordinator: Coordinator) {
        uiViewController.delegate = nil
    }

    final class Coordinator: NSObject, ImagePlaygroundViewController.Delegate {
        let onImageData: (Data) -> Void
        let onCancel: () -> Void
        let onTransferFailure: (String) -> Void
        private var didComplete = false

        init(
            onImageData: @escaping (Data) -> Void,
            onCancel: @escaping () -> Void,
            onTransferFailure: @escaping (String) -> Void
        ) {
            self.onImageData = onImageData
            self.onCancel = onCancel
            self.onTransferFailure = onTransferFailure
        }

        @MainActor
        func imagePlaygroundViewController(
            _ imagePlaygroundViewController: ImagePlaygroundViewController,
            didCreateImageAt imageURL: URL
        ) {
            guard !didComplete else { return }
            do {
                // Image Playground places this file in a temporary sandbox folder.
                // Copy it synchronously before dismissing the native controller.
                let data = try Data(contentsOf: imageURL, options: .mappedIfSafe)
                didComplete = true
                onImageData(data)
            } catch {
                didComplete = true
                onTransferFailure("The approved artwork could not be received from Image Playground: (error.localizedDescription)")
            }
        }

        @MainActor
        func imagePlaygroundViewControllerDidCancel(
            _ imagePlaygroundViewController: ImagePlaygroundViewController
        ) {
            guard !didComplete else { return }
            didComplete = true
            onCancel()
        }
    }
}

enum ImagePlaygroundAvailability {
    static var isAvailable: Bool {
        ImagePlaygroundViewController.isAvailable
    }
}
#else
struct ImagePlaygroundArtworkSheet: View {
    let prompt: String
    let preferredStyle: PuzzleArtworkStylePreference
    let onImageData: (Data) -> Void
    let onCancel: () -> Void
    let onTransferFailure: (String) -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("Image Playground is unavailable on this device.")
            Button("Close", action: onCancel)
        }
        .padding()
    }
}

struct ImagePlaygroundAvailability {
    static let isAvailable = false
}
#endif
