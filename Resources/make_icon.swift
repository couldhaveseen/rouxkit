import AppKit
import Foundation

enum IconGenerationError: Error {
    case invalidArguments
    case unreadableImage
    case bitmapCreationFailed
    case contextCreationFailed
    case pngEncodingFailed
}

func generateIcon(sourcePath: String, destinationPath: String) throws {
    guard let source = NSImage(contentsOfFile: sourcePath) else {
        throw IconGenerationError.unreadableImage
    }

    let sourceSize = source.size
    let cropSide = min(sourceSize.width, sourceSize.height)
    let sourceRect = NSRect(
        x: (sourceSize.width - cropSide) / 2,
        y: (sourceSize.height - cropSide) / 2,
        width: cropSide,
        height: cropSide
    )
    let canvasSize = 1024
    let artworkSize = 800
    let inset = (canvasSize - artworkSize) / 2
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: canvasSize,
        pixelsHigh: canvasSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw IconGenerationError.bitmapCreationFailed
    }
    guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw IconGenerationError.contextCreationFailed
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    NSColor.black.setFill()
    NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize).fill()
    source.draw(
        in: NSRect(x: inset, y: inset, width: artworkSize, height: artworkSize),
        from: sourceRect,
        operation: .sourceOver,
        fraction: 1,
        respectFlipped: false,
        hints: [.interpolation: NSImageInterpolation.high]
    )
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        throw IconGenerationError.pngEncodingFailed
    }
    try png.write(to: URL(fileURLWithPath: destinationPath))
}

guard CommandLine.arguments.count == 3 else {
    fputs("Usage: make_icon.swift <input-image> <output-png>\n", stderr)
    exit(EXIT_FAILURE)
}

do {
    try generateIcon(sourcePath: CommandLine.arguments[1], destinationPath: CommandLine.arguments[2])
} catch {
    fputs("Icon generation failed: \(error)\n", stderr)
    exit(EXIT_FAILURE)
}
