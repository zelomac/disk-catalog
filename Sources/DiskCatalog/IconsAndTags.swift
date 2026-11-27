import AppKit
import SwiftUI

/// A Finder tag: a name and one of the Finder's label colors.
struct FinderTag: Hashable {
    let name: String
    let color: Int  // 0 none, 1 gray, 2 green, 3 purple, 4 blue, 5 yellow, 6 red, 7 orange

    private static let attribute = "com.apple.metadata:_kMDItemUserTags"
    private static let separator: Character = "\u{1E}"

    /// Reads the tags of a file or folder. Most items have none, which costs one quick call.
    static func read(path: String) -> String? {
        let size = getxattr(path, attribute, nil, 0, 0, XATTR_NOFOLLOW)
        guard size > 0 else { return nil }
        var data = Data(count: size)
        let read = data.withUnsafeMutableBytes {
            getxattr(path, attribute, $0.baseAddress, size, 0, XATTR_NOFOLLOW)
        }
        guard read > 0,
              let entries = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String],
              !entries.isEmpty
        else { return nil }
        // Each entry is "Name\nColor"; stored as entries joined by a record separator.
        return entries.joined(separator: String(separator))
    }

    /// Turns the stored text back into tags.
    static func parse(_ stored: String?) -> [FinderTag] {
        guard let stored else { return [] }
        return stored.split(separator: separator).map { entry in
            let parts = entry.split(separator: "\n", maxSplits: 1)
            return FinderTag(name: String(parts.first ?? ""),
                             color: parts.count > 1 ? Int(parts[1]) ?? 0 : 0)
        }
    }

    var swiftUIColor: Color {
        switch color {
        case 1: .gray
        case 2: .green
        case 3: .purple
        case 4: .blue
        case 5: .yellow
        case 6: .red
        case 7: .orange
        default: .secondary
        }
    }
}

/// Colored dots, like the Finder.
struct TagDots: View {
    let tags: [FinderTag]

    var body: some View {
        HStack(spacing: -3) {
            ForEach(tags, id: \.self) { tag in
                Circle()
                    .fill(tag.swiftUIColor)
                    .overlay(Circle().stroke(.background, lineWidth: 1))
                    .frame(width: 9, height: 9)
            }
        }
        .help(tags.map(\.name).joined(separator: ", "))
    }
}

/// Drive icons: captured as PNG when a drive is scanned, shown while it is offline.
@MainActor
enum VolumeIcon {
    private static var cache: [Int64: (data: Data, image: NSImage)] = [:]

    /// The icon the Finder shows for this drive (its custom icon, if it has one).
    static func pngData(for volumeURL: URL) -> Data? {
        let icon = NSWorkspace.shared.icon(forFile: volumeURL.path)
        let pixels = 128
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        icon.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])
    }

    static func image(for volume: CatalogVolume) -> NSImage? {
        guard let data = volume.iconData else { return nil }
        if let cached = cache[volume.id], cached.data == data { return cached.image }
        guard let image = NSImage(data: data) else { return nil }
        cache[volume.id] = (data, image)
        return image
    }
}
