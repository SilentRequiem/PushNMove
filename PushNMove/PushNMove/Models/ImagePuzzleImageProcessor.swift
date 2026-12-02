import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import Vision

enum ImagePuzzleImageError: LocalizedError {
    case invalidData
    case decodingFailed
    case maskUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidData: "The selected file is not a supported image."
        case .decodingFailed: "The image could not be decoded."
        case .maskUnavailable: "Automatic subject detection was unavailable."
        }
    }
}

nonisolated struct ImagePuzzleImageProcessor: Sendable {
    static let maximumDecodeDimension = 1_024

    /// ImageIO creates an orientation-correct thumbnail without first decoding the full-resolution image.
    func decode(_ data: Data, maximumDimension: Int = maximumDecodeDimension) throws -> ImagePixelBuffer {
        guard !data.isEmpty,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw ImagePuzzleImageError.invalidData
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(max(maximumDimension, 32), Self.maximumDecodeDimension),
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ImagePuzzleImageError.decodingFailed
        }
        return try pixels(from: image)
    }

    func foregroundMask(for image: ImagePixelBuffer) throws -> [UInt8] {
        guard #available(iOS 17.0, *) else { throw ImagePuzzleImageError.maskUnavailable }
        let cgImage = try self.cgImage(from: image)
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            throw ImagePuzzleImageError.maskUnavailable
        }
        let buffer = try observation.generateScaledMaskForImage(
            forInstances: observation.allInstances,
            from: handler
        )
        return maskBytes(from: buffer, width: image.width, height: image.height)
    }

    private func pixels(from image: CGImage) throws -> ImagePixelBuffer {
        let width = image.width
        let height = image.height
        var bytes = Array(repeating: UInt8(0), count: width * height * 4)
        guard let context = CGContext(
            data: &bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw ImagePuzzleImageError.decodingFailed }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        // CGContext stores rows from the bottom. Reverse them once so ImagePixelBuffer
        // has the canonical top-left origin used by SwiftUI, Vision, and the grid.
        var pixels: [ImagePixel] = []
        pixels.reserveCapacity(width * height)
        for y in stride(from: height - 1, through: 0, by: -1) {
            for x in 0..<width {
                let offset = (y * width + x) * 4
                pixels.append(ImagePixel(red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2], alpha: bytes[offset + 3]))
            }
        }
        return ImagePixelBuffer(width: width, height: height, pixels: pixels)
    }

    func cgImage(from image: ImagePixelBuffer) throws -> CGImage {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(image.pixels.count * 4)
        for pixel in image.pixels { bytes.append(contentsOf: [pixel.red, pixel.green, pixel.blue, pixel.alpha]) }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let result = CGImage(
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: image.width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else { throw ImagePuzzleImageError.decodingFailed }
        return result
    }

    func foregroundInstanceSummaries(for image: ImagePixelBuffer) throws -> [ForegroundInstanceSummary] {
        guard #available(iOS 17.0, *) else { throw ImagePuzzleImageError.maskUnavailable }
        let cgImage = try cgImage(from: image)
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([request])
        guard let observation = request.results?.first else { throw ImagePuzzleImageError.maskUnavailable }
        let relativeArea = 1.0 / Double(max(1, observation.allInstances.count))
        return observation.allInstances.map { instance in
            ForegroundInstanceSummary(id: instance, relativeArea: relativeArea, maskAvailable: true)
        }
    }

    func dominantColors(in image: ImagePixelBuffer, mask: [UInt8]?) -> [ImagePixel] {
        let selected = image.pixels.enumerated().compactMap { element -> ImagePixel? in
            let index = element.offset
            let pixel = element.element
            let isForeground = mask.map { $0.indices.contains(index) && $0[index] > 64 } ?? true
            guard pixel.alpha > 0, isForeground else { return nil }
            return pixel
        }
        return Array(selected.prefix(5))
    }

    private func maskBytes(from buffer: CVPixelBuffer, width: Int, height: Int) -> [UInt8] {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return [] }
        let maskWidth = CVPixelBufferGetWidth(buffer)
        let maskHeight = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        var result = Array(repeating: UInt8(0), count: width * height)
        for y in 0..<height {
            let sourceY = min(maskHeight - 1, y * maskHeight / height)
            let row = base.advanced(by: sourceY * rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width {
                result[y * width + x] = row[min(maskWidth - 1, x * maskWidth / width)]
            }
        }
        return result
    }
}
