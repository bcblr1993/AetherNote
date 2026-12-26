import AppKit
import Foundation
import AetherNoteCore

/// Stores local photo & screenshot attachments offline under `<data-dir>/media/` with 0700/0600 permissions.
final class AttachmentStore: @unchecked Sendable {
    let mediaDirectory: URL
    private let cache = NSCache<NSString, NSImage>()

    init(dataDirectory: URL) {
        self.mediaDirectory = dataDirectory.appendingPathComponent("media", isDirectory: true)
        cache.countLimit = 120
    }

    func url(for filename: String) -> URL? {
        guard Entry.isValidAttachmentName(filename) else { return nil }
        return mediaDirectory.appendingPathComponent(filename)
    }

    func save(image: NSImage, maxDimension: CGFloat = 2048) throws -> String {
        let jpegData = try encodeJPEG(image: image, maxDimension: maxDimension)
        try FileManager.default.createDirectory(
            at: mediaDirectory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let filename = "\(UUID().uuidString.lowercased()).jpg"
        let destination = mediaDirectory.appendingPathComponent(filename)
        try jpegData.write(to: destination, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: destination.path)
        if let decoded = NSImage(data: jpegData) {
            cache.setObject(decoded, forKey: filename as NSString)
        }
        return filename
    }

    func save(fileURL: URL, maxDimension: CGFloat = 2048) throws -> String {
        guard let image = NSImage(contentsOf: fileURL) else {
            throw NSError(domain: "AetherNote.Attachment", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unsupported image file."])
        }
        return try save(image: image, maxDimension: maxDimension)
    }

    func image(for filename: String) -> NSImage? {
        if let cached = cache.object(forKey: filename as NSString) { return cached }
        guard let fileURL = url(for: filename),
              FileManager.default.fileExists(atPath: fileURL.path),
              let loaded = NSImage(contentsOf: fileURL) else { return nil }
        cache.setObject(loaded, forKey: filename as NSString)
        return loaded
    }

    func remove(filename: String) {
        cache.removeObject(forKey: filename as NSString)
        guard let fileURL = url(for: filename) else { return }
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func encodeJPEG(image: NSImage, maxDimension: CGFloat) throws -> Data {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw NSError(domain: "AetherNote.Attachment", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to decode image."])
        }
        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)
        let scale = min(1.0, maxDimension / max(width, height, 1))
        let targetW = max(1, Int((width * scale).rounded()))
        let targetH = max(1, Int((height * scale).rounded()))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetW,
            pixelsHigh: targetH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw NSError(domain: "AetherNote.Attachment", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate image buffer."])
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        NSColor.white.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: targetW, height: targetH)).fill()
        NSImage(cgImage: cgImage, size: NSSize(width: targetW, height: targetH))
            .draw(in: NSRect(x: 0, y: 0, width: targetW, height: targetH))
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.84]) else {
            throw NSError(domain: "AetherNote.Attachment", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to encode JPEG."])
        }
        return data
    }
}
