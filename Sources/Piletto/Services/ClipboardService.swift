import AppKit
import Foundation
import UniformTypeIdentifiers

enum ClipboardService {
    static func copy(_ string: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    static func readImage() -> NSImage? {
        let pasteboard = NSPasteboard.general

        if let image = NSImage(pasteboard: pasteboard), image.isValid, image.size.width > 0 {
            return image
        }

        if let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] {
            for url in urls {
                let type = UTType(filenameExtension: url.pathExtension)
                guard type?.conforms(to: .image) == true,
                      let image = NSImage(contentsOf: url),
                      image.isValid else { continue }
                return image
            }
        }

        return nil
    }

    static func readColor() -> NSColor? {
        let pasteboard = NSPasteboard.general
        guard pasteboard.canReadObject(forClasses: [NSColor.self], options: nil),
              let colors = pasteboard.readObjects(forClasses: [NSColor.self], options: nil) as? [NSColor],
              let color = colors.first
        else { return nil }
        return color
    }
}
