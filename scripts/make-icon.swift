#!/usr/bin/env swift
// Usage: scripts/make-icon.swift
// Draws the app icon, Resources/bradipo.icns, from the sloth in Resources/Sloth.svg, and writes the sloth's shapes
// as the layers of Resources/bradipo.icon. Run it after changing the drawing, and commit the files it changes.
// scripts/build-app.sh copies bradipo.icns and compiles bradipo.icon as they are, so a build doesn't run this.
//
// macOS shows bradipo.icon, whose layers it can darken, tint or make clear each on its own. bradipo.icns is the
// fallback that Xcode also gives an app with such an icon. A build without Xcode can't compile bradipo.icon, so it
// shows bradipo.icns.
//
// The icon is the sloth on a blue square, which it fills to the edges. macOS 27 cuts such an icon to the shape of
// its app icons and lights the edge. Given a background with rounded corners of its own, it lifts the drawing off
// the background and gives it a shadow. And it sets these on a gray plate: a drawing without a background, a PNG
// with a palette, and the 16 and 32 point icons of 1x displays, if the file has the ARGB bitmaps that iconutil
// writes for them (ic04, ic05) or PNGs for them (icp4, icp5). macOS draws those PNGs as noise on the plate. So the
// file holds true-color PNGs only, and none for those two icons: macOS draws them from the others. It scales the
// 1024 pixel image down well to 128 pixels and above. Its 64 and 32 pixel icons come out soft that way, so the
// file has those two as well.
import AppKit
import zlib

/// The side of the icon's square, in the units of Sloth.svg: the sloth was traced from a logo of 1254 pixels.
let side = 1254.0
/// Where the square of Sloth.svg lies in the icon's, from the bottom left, which is where the sloth is in that logo.
let slothFrame = CGRect(x: 101, y: 96, width: 1054, height: 1054)
/// The blue of the square, which BreakOverlay.swift also draws behind the sloth, and bradipo.icon fills its own with.
let sky = CGColor(srgbRed: 142 / 255, green: 210 / 255, blue: 253 / 255, alpha: 1)

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources")
let slothFile = resources.appendingPathComponent("Sloth.svg")
guard let sloth = NSImageRep(contentsOf: slothFile) else {
    fail("Can't read \(slothFile.path)")
}

/// The icon as a PNG of `pixels` by `pixels`.
func png(pixels: Int) -> Data {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(sky)
    context.fill(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    // The sloth's frame rarely starts on a pixel. The image representation draws the curves where they belong. An
    // NSImage would draw them into whole pixels first and stretch those over the frame, which blurs the edges.
    let scale = CGFloat(pixels) / side
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    sloth.draw(in: slothFrame.applying(CGAffineTransform(scaleX: scale, y: scale)))
    NSGraphicsContext.current = nil

    // The PNG is written here and not by ImageIO. Either keeps every pixel as it was drawn, but ImageIO's file of
    // the 1024 pixel image takes 57 KB by default and 51 KB with its row filter off, and this one takes 33 KB. That
    // comes of zlib's best compression and of leaving the rows as they are: each follows a 0 for the PNG filter
    // that does so. Any other filter makes the file larger, as most of a row is a run of one color.
    let bitmap = UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self),
                                     count: pixels * pixels * 4)
    var rows = [UInt8]()
    rows.reserveCapacity(pixels * (pixels * 3 + 1))
    for pixel in 0..<pixels * pixels {
        if pixel % pixels == 0 { rows.append(0) }
        // Red, green and blue. The fourth byte of a pixel is unused.
        rows += bitmap[pixel * 4..<pixel * 4 + 3]
    }
    var length = compressBound(uLong(rows.count))
    var packed = [UInt8](repeating: 0, count: Int(length))
    guard compress2(&packed, &length, rows, uLong(rows.count), Z_BEST_COMPRESSION) == Z_OK else {
        fail("Can't compress the \(pixels) pixel image")
    }

    func chunk(_ type: String, _ body: [UInt8]) -> Data {
        let checked = Array(type.utf8) + body
        return bigEndian(body.count) + checked + bigEndian(Int(crc32(0, checked, uInt(checked.count))))
    }
    return Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        // 8 bits per channel of RGB.
        + chunk("IHDR", Array(bigEndian(pixels) + bigEndian(pixels)) + [8, 2, 0, 0, 0])
        + chunk("sRGB", [0])
        + chunk("IDAT", Array(packed[..<Int(length)]))
        + chunk("IEND", [])
}

func bigEndian(_ number: Int) -> Data {
    withUnsafeBytes(of: UInt32(number).bigEndian) { Data($0) }
}

// An icns file is a list of images, each under the type that says its size, and these three types hold PNGs.
// iconutil would write the list from a folder of the PNGs, but it encodes them again as ImageIO does, which makes the
// file 61 KB and not 36.
var images = Data()
for (type, pixels) in [("ic11", 32), ("ic12", 64), ("ic10", 1024)] {
    let image = png(pixels: pixels)
    images += Data(type.utf8) + bigEndian(image.count + 8) + image
}
let icon = resources.appendingPathComponent("bradipo.icns")
do {
    // Atomic, so that a write that fails leaves the icon that was there.
    try (Data("icns".utf8) + bigEndian(images.count + 8) + images).write(to: icon, options: .atomic)
} catch {
    fail("Can't write \(icon.path): \(error.localizedDescription)")
}
print("Wrote \(icon.path)")

// bradipo.icon has a layer for each shape of Sloth.svg, which draws them from the back: the fur, the face, and the
// eyes. Each layer is the icon's whole square, which Icon Composer draws 1024 points wide, with its shape where the
// sloth is in bradipo.icns. The view box says where that is from the top left, which is where SVG measures from.
let layers = ["Fur", "Face", "Eyes"]
let shapes: [Substring]
do {
    let drawing = try String(contentsOf: slothFile, encoding: .utf8)
    shapes = try drawing.matches(of: Regex("<path[^>]*/>")).map { drawing[$0.range] }
} catch {
    fail("Can't read \(slothFile.path): \(error.localizedDescription)")
}
guard shapes.count == layers.count else {
    fail("\(slothFile.path) has \(shapes.count) shapes, but bradipo.icon has \(layers.count) layers")
}
let viewBox = [-slothFrame.minX, slothFrame.maxY - side, side, side].map { String(Int($0)) }.joined(separator: " ")
let layerFolder = resources.appendingPathComponent("bradipo.icon/Assets")
for (name, shape) in zip(layers, shapes) {
    let layer = layerFolder.appendingPathComponent("\(name).svg")
    let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="\(viewBox)">
        \(shape)
        </svg>

        """
    do {
        try Data(svg.utf8).write(to: layer, options: .atomic)
    } catch {
        fail("Can't write \(layer.path): \(error.localizedDescription)")
    }
    print("Wrote \(layer.path)")
}
