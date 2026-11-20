import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

enum LevelQRImage {
    private static let context = CIContext()

    static func make(text: String) -> UIImage? {
        let generator = CIFilter.qrCodeGenerator()
        generator.message = Data(text.utf8)
        generator.correctionLevel = "M"

        guard let output = generator.outputImage else {
            return nil
        }

        let scale = max(4, Int(900 / output.extent.width))
        let enlarged = output.transformed(
            by: CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale))
        )

        guard let image = context.createCGImage(
            enlarged, from: enlarged.extent
        ) else {
            return nil
        }

        return UIImage(cgImage: image)
    }
}

struct LevelActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: items,
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ controller: UIActivityViewController,
        context: Context
    ) {}
}

struct LevelShareView: View {
    let saved: SavedCustomLevel

    @Environment(\.dismiss) private var dismiss
    @State private var showingShare = false
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let code = try? LevelShareCodec.encode(saved),
                   let qr = LevelQRImage.make(text: code) {
                    VStack(spacing: 12) {
                        Text(saved.name)
                            .font(.title3.bold())

                        Text("\(saved.level.width) × \(saved.level.height)")
                            .foregroundStyle(.secondary)

                        Image(uiImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 280)
                            .padding(12)
                            .background(.white, in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("QR code for \(saved.name)")

                        HStack(spacing: 12) {
                            Button("Share QR") {
                                showingShare = true
                            }
                            .buttonStyle(.borderedProminent)

                            Button(copied ? "Copied" : "Copy Code") {
                                UIPasteboard.general.string = code
                                copied = true
                            }
                            .buttonStyle(.bordered)
                        }

                        Text("Share the QR image or copy the code. Only Push N' Move can import this format.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .sheet(isPresented: $showingShare) {
                        LevelActivitySheet(items: [qr, code])
                    }
                } else {
                    ContentUnavailableView(
                        "Unable to Create QR",
                        systemImage: "qrcode",
                        description: Text("Check the level and its name.")
                    )
                }
            }
            .navigationTitle("Share Level")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
    }
}
