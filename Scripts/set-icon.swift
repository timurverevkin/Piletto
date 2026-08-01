#!/usr/bin/env swift
import AppKit
import Foundation

/// Apply a .icns (or image) as the custom Finder icon for a file/folder/symlink.
let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("usage: set-icon.swift <target> <icon.icns|png>\n", stderr)
    exit(1)
}
let target = URL(fileURLWithPath: args[1])
let iconURL = URL(fileURLWithPath: args[2])
guard let image = NSImage(contentsOf: iconURL) else {
    fputs("could not load icon: \(iconURL.path)\n", stderr)
    exit(1)
}
let ok = NSWorkspace.shared.setIcon(image, forFile: target.path, options: [])
if !ok {
    fputs("setIcon failed for \(target.path)\n", stderr)
    exit(1)
}
print("Icon set on \(target.path)")
