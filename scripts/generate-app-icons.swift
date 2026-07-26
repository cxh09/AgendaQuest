#!/usr/bin/env swift

import AppKit
import Foundation

struct IconVariant {
    let filename: String
    let size: Int
    let artworkScale: CGFloat
}

enum GeneratorError: LocalizedError {
    case usage
    case unreadableSource(String)
    case bitmapCreation
    case pngEncoding

    var errorDescription: String? {
        switch self {
        case .usage:
            return "Usage: generate-app-icons.swift <foreground.png> <output-directory> [preview.png]"
        case let .unreadableSource(path):
            return "Could not read foreground image at \(path)"
        case .bitmapCreation:
            return "Could not create an icon bitmap"
        case .pngEncoding:
            return "Could not encode an icon as PNG"
        }
    }
}

let variants = [
    IconVariant(filename: "app-icon-512.png", size: 512, artworkScale: 0.94),
    IconVariant(filename: "app-icon-192.png", size: 192, artworkScale: 0.94),
    IconVariant(filename: "app-icon-maskable-512.png", size: 512, artworkScale: 0.72),
    IconVariant(filename: "app-icon-maskable-192.png", size: 192, artworkScale: 0.72),
    IconVariant(filename: "apple-touch-icon.png", size: 180, artworkScale: 0.90),
    IconVariant(filename: "favicon-32x32.png", size: 32, artworkScale: 0.98),
    IconVariant(filename: "favicon-16x16.png", size: 16, artworkScale: 0.98),
]

func makeColor(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
    NSColor(srgbRed: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
}

func makeBitmap(width: Int, height: Int) throws -> NSBitmapImageRep {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bitmapFormat: [],
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw GeneratorError.bitmapCreation
    }
    bitmap.size = NSSize(width: width, height: height)
    return bitmap
}

func withBitmapContext(_ bitmap: NSBitmapImageRep, draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)
    context?.imageInterpolation = .high
    NSGraphicsContext.current = context
    draw()
    context?.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
}

func renderIcon(foreground: NSImage, size: Int, artworkScale: CGFloat) throws -> NSBitmapImageRep {
    let bitmap = try makeBitmap(width: size, height: size)
    let canvas = NSRect(x: 0, y: 0, width: size, height: size)

    withBitmapContext(bitmap) {
        let background = NSGradient(
            starting: makeColor(248, 251, 255),
            ending: makeColor(232, 237, 255)
        )!
        background.draw(in: canvas, angle: -45)

        let artworkSize = CGFloat(size) * artworkScale
        let artworkRect = NSRect(
            x: (CGFloat(size) - artworkSize) / 2,
            y: (CGFloat(size) - artworkSize) / 2,
            width: artworkSize,
            height: artworkSize
        )
        foreground.draw(
            in: artworkRect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: true,
            hints: [.interpolation: NSImageInterpolation.high]
        )
    }

    return bitmap
}

func writePNG(_ bitmap: NSBitmapImageRep, to url: URL) throws {
    guard let data = bitmap.representation(using: .png, properties: [.compressionFactor: 0.9]) else {
        throw GeneratorError.pngEncoding
    }
    try data.write(to: url, options: .atomic)
}

func drawPreviewImage(
    _ image: NSImage,
    in rect: NSRect,
    clippingPath: NSBezierPath? = nil
) {
    NSGraphicsContext.saveGraphicsState()
    clippingPath?.addClip()
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
}

func renderMaskPreview(regular: NSImage, maskable: NSImage, to url: URL) throws {
    let width = 1120
    let height = 400
    let bitmap = try makeBitmap(width: width, height: height)
    let iconSize: CGFloat = 280
    let y: CGFloat = 60
    let positions: [CGFloat] = [60, 420, 780]

    withBitmapContext(bitmap) {
        makeColor(242, 244, 248).setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()

        NSShadow().apply {
            $0.shadowColor = NSColor.black.withAlphaComponent(0.16)
            $0.shadowBlurRadius = 18
            $0.shadowOffset = NSSize(width: 0, height: -5)
        }

        let squareRect = NSRect(x: positions[0], y: y, width: iconSize, height: iconSize)
        let roundedRect = NSRect(x: positions[1], y: y, width: iconSize, height: iconSize)
        let circleRect = NSRect(x: positions[2], y: y, width: iconSize, height: iconSize)

        drawPreviewImage(
            regular,
            in: squareRect,
            clippingPath: NSBezierPath(roundedRect: squareRect, xRadius: 62, yRadius: 62)
        )
        drawPreviewImage(
            maskable,
            in: roundedRect,
            clippingPath: NSBezierPath(roundedRect: roundedRect, xRadius: 112, yRadius: 112)
        )
        drawPreviewImage(
            maskable,
            in: circleRect,
            clippingPath: NSBezierPath(ovalIn: circleRect)
        )
    }

    try writePNG(bitmap, to: url)
}

extension NSShadow {
    fileprivate func apply(_ configure: (NSShadow) -> Void) {
        configure(self)
        set()
    }
}

do {
    guard CommandLine.arguments.count == 3 || CommandLine.arguments.count == 4 else {
        throw GeneratorError.usage
    }

    let foregroundPath = CommandLine.arguments[1]
    let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    guard let foreground = NSImage(contentsOfFile: foregroundPath) else {
        throw GeneratorError.unreadableSource(foregroundPath)
    }

    try FileManager.default.createDirectory(
        at: outputDirectory,
        withIntermediateDirectories: true
    )

    var rendered: [String: URL] = [:]
    for variant in variants {
        let bitmap = try renderIcon(
            foreground: foreground,
            size: variant.size,
            artworkScale: variant.artworkScale
        )
        let outputURL = outputDirectory.appendingPathComponent(variant.filename)
        try writePNG(bitmap, to: outputURL)
        rendered[variant.filename] = outputURL
        print("Generated \(variant.filename) (\(variant.size)x\(variant.size))")
    }

    if CommandLine.arguments.count == 4,
       let regularURL = rendered["app-icon-512.png"],
       let maskableURL = rendered["app-icon-maskable-512.png"],
       let regular = NSImage(contentsOf: regularURL),
       let maskable = NSImage(contentsOf: maskableURL) {
        let previewURL = URL(fileURLWithPath: CommandLine.arguments[3])
        try FileManager.default.createDirectory(
            at: previewURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try renderMaskPreview(regular: regular, maskable: maskable, to: previewURL)
        print("Generated mask preview at \(previewURL.path)")
    }
} catch {
    fputs("Error: \(error.localizedDescription)\n", stderr)
    exit(1)
}
