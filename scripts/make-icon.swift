#!/usr/bin/env swift
// Usage: scripts/make-icon.swift
// Draws the app icon, Resources/bradipo.icns, from the sloth in Resources/Sloth.svg. Run it after changing the
// drawing, and commit the icon with it. scripts/build-app.sh copies the icon as it is, so a build doesn't run this.
//
// The icon is the sloth on a blue square, which it fills to the edges. macOS 27 cuts such an icon to the shape of
// its app icons and lights the edge. Given a background with rounded corners of its own, it lifts the drawing off
// the background and gives it a shadow. And it sets these on a gray plate: a drawing without a background, a PNG
// with a palette, and the 16 and 32 pixel images that iconutil writes. So this writes the file without iconutil,
// with true-color PNGs only. macOS scales the 1024 pixel one down well to 128 pixels and above. Its 64 and 32 pixel
// icons come out soft that way, so the file has those two as well.
import AppKit
import zlib

/// The side of the icon's square, in the units of Sloth.svg: the sloth was traced from a logo of 1254 pixels.
let side = 1254.0
/// Where the square of Sloth.svg lies in the icon's, from the bottom left, which is where the sloth is in that logo.
let slothFrame = CGRect(x: 101, y: 96, width: 1054, height: 1054)
/// The blue of the square, which BreakOverlay.swift also draws behind the sloth.
let sky = 0x8ED2FD

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources")
let slothFile = resources.appendingPathComponent("Sloth.svg")
guard let sloth = NSImageRep(contentsOf: slothFile), let svg = try? String(contentsOf: slothFile, encoding: .utf8)
else {
    fail("Can't read \(slothFile.path)")
}

typealias Color = SIMD3<Int>
func color(_ hex: Int) -> Color { Color(hex >> 16, hex >> 8 & 0xFF, hex & 0xFF) }
/// The colors that the icon is filled with.
let fills = [color(sky)] + svg.matches(of: #/fill="#([0-9a-fA-F]{6})"/#).map { color(Int($0.1, radix: 16)!) }
/// Every color a pixel of the icon can have: the fills, and 15 even mixes of each two of them. A pixel on an edge is a
/// mix of the two fills it lies between. With every mix that drawing the edge makes, the 1024 pixel image takes 33 KB.
/// With these it takes 21 KB, and no pixel of it is more than 14 of 255 away from the color it was drawn in.
var palette = fills
for (index, first) in fills.enumerated() {
    for second in fills[(index + 1)...] {
        for sixteenths in 1..<16 {
            palette.append((first &* (16 - sixteenths) &+ second &* sixteenths &+ 8) / 16)
        }
    }
}
func distance(_ first: Color, _ second: Color) -> Int {
    let apart = first &- second
    return (apart &* apart).wrappedSum()
}

/// The icon as a PNG of `pixels` by `pixels`.
func png(pixels: Int) -> Data {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let fill = fills[0]
    context.setFillColor(CGColor(srgbRed: CGFloat(fill.x) / 255, green: CGFloat(fill.y) / 255,
                                 blue: CGFloat(fill.z) / 255, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    // The sloth's frame rarely starts on a pixel. The image representation draws the curves where they belong. An
    // NSImage would draw them into whole pixels first and stretch those over the frame, which blurs the edges.
    let scale = CGFloat(pixels) / side
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    sloth.draw(in: slothFrame.applying(CGAffineTransform(scaleX: scale, y: scale)))
    NSGraphicsContext.current = nil

    // The rows, top to bottom, each after a 0 for the PNG filter that leaves it as it is. Any other filter makes
    // the file larger, as most of a row is a run of one color.
    let bitmap = context.data!.assumingMemoryBound(to: UInt8.self)
    var rows = [UInt8]()
    rows.reserveCapacity(pixels * (pixels * 3 + 1))
    for pixel in 0..<pixels * pixels {
        if pixel % pixels == 0 { rows.append(0) }
        var color = Color(Int(bitmap[pixel * 4]), Int(bitmap[pixel * 4 + 1]), Int(bitmap[pixel * 4 + 2]))
        if !fills.contains(color) {
            let drawn = color
            color = palette.min { distance($0, drawn) < distance($1, drawn) }!
            // A pixel where three fills meet is up to 27 away from any mix of two. One that's further than 32 on
            // every channel has a color that the palette lacks, so the icon would come out in the wrong colors.
            guard distance(color, drawn) <= 3 * 32 * 32 else {
                fail("\(slothFile.path) has a color that isn't a fill=\"#rrggbb\" or a mix of two of them")
            }
        }
        rows += [UInt8(color.x), UInt8(color.y), UInt8(color.z)]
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
var images = Data()
for (type, pixels) in [("ic11", 32), ("ic12", 64), ("ic10", 1024)] {
    let image = png(pixels: pixels)
    images += Data(type.utf8) + bigEndian(image.count + 8) + image
}
let icon = resources.appendingPathComponent("bradipo.icns")
do {
    try (Data("icns".utf8) + bigEndian(images.count + 8) + images).write(to: icon)
} catch {
    fail("Can't write \(icon.path): \(error.localizedDescription)")
}
print("Wrote \(icon.path)")
