import CoreImage.CIFilterBuiltins
import CoreTransferable
import SwiftUI
import UIKit

/// Export a real document, not a file:// link displayed as plain text.
struct NativeLevelShareItem: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pushNMoveLevel) { item in
            SentTransferredFile(item.url)
        }
    }
}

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
    @State private var copiedLink = false
    @State private var fileShareURL: URL?
    @State private var fileShareError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let code = try? LevelShareCodec.encode(saved),
                   let link = LevelDeepLink.makeURL(for: code),
                   let qr = LevelQRImage.make(text: link.absoluteString) {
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

                            Button(copiedLink ? "Link Copied" : "Copy Link") {
                                UIPasteboard.general.url = link
                                copiedLink = true
                            }
                            .buttonStyle(.bordered)

                            Button(copied ? "Copied" : "Copy Code") {
                                UIPasteboard.general.string = code
                                copied = true
                            }
                            .buttonStyle(.bordered)
                        }

                        Text("Scan this QR with the iPhone Camera to open Push N' Move, or use Scan QR inside the app. Copy Code also works with older versions.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .sheet(isPresented: $showingShare) {
                        LevelActivitySheet(items: [qr, link.absoluteString])
                    }
                } else {
                    ContentUnavailableView(
                        "Unable to Create QR",
                        systemImage: "qrcode",
                        description: Text(qrFailureMessage)
                    )
                }

                VStack(spacing: 10) {
                    Divider()
                    Label("Native Level File", systemImage: "square.and.arrow.up")
                        .font(.headline)

                    if let fileShareURL {
                        ShareLink(
                            item: NativeLevelShareItem(url: fileShareURL),
                            preview: SharePreview(
                                saved.name,
                                image: Image(systemName: "doc.text")
                            )
                        ) {
                            Label("Share .pnm File", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button {
                            prepareNativeFile()
                        } label: {
                            Label("Prepare .pnm File", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    Text("Use AirDrop, Messages, or Save to Files. The .pnm file keeps the complete level board and can be imported on another device.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    if let fileShareError {
                        Text(fileShareError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .navigationTitle("Share Level")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if fileShareURL == nil {
                    prepareNativeFile()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var qrFailureMessage: String {
        do {
            _ = try LevelShareCodec.encode(saved)
            return "Unable to create the QR image. Share the .pnm file below instead."
        } catch LevelShareError.unsupportedColorIndex {
            return "This puzzle uses colors outside the compact QR format. Share the .pnm file below to preserve every color."
        } catch LevelShareError.codeTooLong {
            return "This puzzle is too large for QR sharing. Share the .pnm file below instead."
        } catch {
            return "Check the level and its name, or try sharing the native puzzle file."
        }
    }

    private func prepareNativeFile() {
        do {
            fileShareURL = try LevelFileCodec.makeTemporaryShareURL(for: saved)
            fileShareError = nil
        } catch let error as LevelFileError {
            fileShareURL = nil
            fileShareError = error.message
        } catch {
            fileShareURL = nil
            fileShareError = "Unable to prepare the level file for sharing."
        }
    }
}
