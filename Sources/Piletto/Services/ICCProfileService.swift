import AppKit
import CoreGraphics
import Foundation
import UniformTypeIdentifiers

struct ICCProfileInfo: Identifiable, Hashable {
    var id: String { url.path }
    let url: URL
    let displayName: String
    /// Documented TAC ceiling when known from profile naming; ColorSync tables enforce the real limit.
    let inkLimitPercent: Int?

    static let genericPath = "__generic_cmyk__"
}

struct CMYKValues: Equatable {
    var cyan: Double
    var magenta: Double
    var yellow: Double
    var black: Double
    var profileName: String
    var inkLimitPercent: Int?

    var tacPercent: Double {
        (cyan + magenta + yellow + black) * 100
    }

    var formatted: String {
        String(
            format: "cmyk(%.0f%%, %.0f%%, %.0f%%, %.0f%%)",
            cyan * 100,
            magenta * 100,
            yellow * 100,
            black * 100
        )
    }

    var detailCaption: String {
        var parts = [profileName]
        parts.append(String(format: "TAC %.0f%%", tacPercent))
        if let inkLimitPercent {
            parts.append(String(format: "≤ %d%%", inkLimitPercent))
        }
        return parts.joined(separator: " · ")
    }
}

enum ICCProfileService {
    static func installedCMYKProfiles() -> [ICCProfileInfo] {
        var results: [ICCProfileInfo] = []
        var seen = Set<String>()

        if let generic = genericCMYKInfo() {
            results.append(generic)
            seen.insert(generic.id)
        }

        let dirs = [
            URL(fileURLWithPath: "/System/Library/ColorSync/Profiles", isDirectory: true),
            URL(fileURLWithPath: "/Library/ColorSync/Profiles", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/ColorSync/Profiles", isDirectory: true)
        ]

        let fm = FileManager.default
        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in items {
                let ext = url.pathExtension.lowercased()
                guard ext == "icc" || ext == "icm" else { continue }
                guard isCMYKProfile(at: url) else { continue }
                let path = url.path
                guard !seen.contains(path) else { continue }
                seen.insert(path)
                let name = url.deletingPathExtension().lastPathComponent
                results.append(
                    ICCProfileInfo(
                        url: url,
                        displayName: name,
                        inkLimitPercent: inkLimitHint(forDisplayName: name)
                    )
                )
            }
        }

        return results.sorted {
            if $0.id == ICCProfileInfo.genericPath { return true }
            if $1.id == ICCProfileInfo.genericPath { return false }
            return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    static func selectedProfile() -> ICCProfileInfo? {
        let profiles = installedCMYKProfiles()
        let stored = UserDefaults.standard.string(forKey: AppStorageKey.cmykICCProfilePath)

        if let stored {
            if stored == ICCProfileInfo.genericPath {
                return profiles.first { $0.id == ICCProfileInfo.genericPath } ?? profiles.first
            }
            if let match = profiles.first(where: { $0.url.path == stored }) {
                return match
            }
            let url = URL(fileURLWithPath: stored)
            if isCMYKProfile(at: url) {
                let name = url.deletingPathExtension().lastPathComponent
                return ICCProfileInfo(
                    url: url,
                    displayName: name,
                    inkLimitPercent: inkLimitHint(forDisplayName: name)
                )
            }
        }
        return profiles.first
    }

    static func setSelectedProfile(_ profile: ICCProfileInfo) {
        if profile.id == ICCProfileInfo.genericPath || profile.url.path == ICCProfileInfo.genericPath {
            UserDefaults.standard.set(ICCProfileInfo.genericPath, forKey: AppStorageKey.cmykICCProfilePath)
        } else {
            UserDefaults.standard.set(profile.url.path, forKey: AppStorageKey.cmykICCProfilePath)
        }
    }

    @MainActor
    @discardableResult
    static func chooseCustomProfile() -> ICCProfileInfo? {
        let panel = NSOpenPanel()
        var types: [UTType] = []
        if let icc = UTType(filenameExtension: "icc") { types.append(icc) }
        if let icm = UTType(filenameExtension: "icm") { types.append(icm) }
        panel.allowedContentTypes = types.isEmpty ? [.data] : types
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = L10n.t("cmyk_choose_profile")
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        guard isCMYKProfile(at: url) else { return nil }
        let name = url.deletingPathExtension().lastPathComponent
        let info = ICCProfileInfo(
            url: url,
            displayName: name,
            inkLimitPercent: inkLimitHint(forDisplayName: name)
        )
        setSelectedProfile(info)
        return info
    }

    /// sRGB → CMYK through ColorSync / selected ICC profile (relative colorimetric).
    static func convertRGBToCMYK(red: Double, green: Double, blue: Double) -> CMYKValues {
        let profile = selectedProfile()
        let source = NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)

        if let space = nsColorSpace(for: profile),
           let converted = source.usingColorSpace(space) {
            var c: CGFloat = 0
            var m: CGFloat = 0
            var y: CGFloat = 0
            var k: CGFloat = 0
            var a: CGFloat = 0
            converted.getCyan(&c, magenta: &m, yellow: &y, black: &k, alpha: &a)
            return CMYKValues(
                cyan: clamp01(Double(c)),
                magenta: clamp01(Double(m)),
                yellow: clamp01(Double(y)),
                black: clamp01(Double(k)),
                profileName: profile?.displayName ?? "Generic CMYK",
                inkLimitPercent: profile?.inkLimitPercent
            )
        }

        // CGColorSpace path (Generic CMYK / ICC data)
        if let cgSpace = cgColorSpace(for: profile) {
            let cgSource = CGColor(srgbRed: red, green: green, blue: blue, alpha: 1)
            if let converted = cgSource.converted(
                to: cgSpace,
                intent: CGColorRenderingIntent.relativeColorimetric,
                options: nil as CFDictionary?
            ),
               let comps = converted.components,
               comps.count >= 4 {
                return CMYKValues(
                    cyan: clamp01(Double(comps[0])),
                    magenta: clamp01(Double(comps[1])),
                    yellow: clamp01(Double(comps[2])),
                    black: clamp01(Double(comps[3])),
                    profileName: profile?.displayName ?? "Generic CMYK",
                    inkLimitPercent: profile?.inkLimitPercent
                )
            }
        }

        let fallback = naiveCMYK(red: red, green: green, blue: blue)
        return CMYKValues(
            cyan: fallback.c,
            magenta: fallback.m,
            yellow: fallback.y,
            black: fallback.k,
            profileName: profile?.displayName ?? "Generic CMYK",
            inkLimitPercent: profile?.inkLimitPercent
        )
    }

    private static func isCMYKProfile(at url: URL) -> Bool {
        guard let space = nsColorSpace(fromFile: url) else { return false }
        return space.colorSpaceModel == .cmyk
    }

    private static func nsColorSpace(for profile: ICCProfileInfo?) -> NSColorSpace? {
        guard let profile else {
            return NSColorSpace.genericCMYK
        }
        if profile.id == ICCProfileInfo.genericPath || profile.url.path == ICCProfileInfo.genericPath {
            return NSColorSpace.genericCMYK
        }
        return nsColorSpace(fromFile: profile.url) ?? NSColorSpace.genericCMYK
    }

    private static func nsColorSpace(fromFile url: URL) -> NSColorSpace? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return NSColorSpace(iccProfileData: data)
    }

    private static func cgColorSpace(for profile: ICCProfileInfo?) -> CGColorSpace? {
        if let profile,
           profile.id != ICCProfileInfo.genericPath,
           profile.url.path != ICCProfileInfo.genericPath,
           let data = try? Data(contentsOf: profile.url),
           let space = CGColorSpace(iccData: data as CFData),
           space.model == .cmyk {
            return space
        }
        return CGColorSpace(name: CGColorSpace.genericCMYK)
    }

    private static func genericCMYKInfo() -> ICCProfileInfo? {
        let candidates = [
            "/System/Library/ColorSync/Profiles/Generic CMYK Profile.icc",
            "/System/Library/ColorSync/Profiles/GenericCMYK.icc"
        ]
        for path in candidates {
            let url = URL(fileURLWithPath: path)
            if isCMYKProfile(at: url) {
                return ICCProfileInfo(url: url, displayName: "Generic CMYK", inkLimitPercent: 400)
            }
        }
        return ICCProfileInfo(
            url: URL(fileURLWithPath: ICCProfileInfo.genericPath),
            displayName: "Generic CMYK",
            inkLimitPercent: 400
        )
    }

    private static func inkLimitHint(forDisplayName name: String) -> Int? {
        let n = name.lowercased()
        if n.contains("swop") { return 300 }
        if n.contains("gracol") { return 320 }
        if n.contains("fogra39") || n.contains("iso coated v2") { return 330 }
        if n.contains("fogra51") || n.contains("fogra52") { return 300 }
        if n.contains("japan color") || n.contains("japancolor") { return 350 }
        if n.contains("uncoated") { return 260 }
        if n.contains("newspaper") { return 240 }
        if n.contains("generic cmyk") || n.contains("genericcmyk") { return 400 }
        return nil
    }

    private static func naiveCMYK(red: Double, green: Double, blue: Double) -> (c: Double, m: Double, y: Double, k: Double) {
        let k = 1 - max(red, green, blue)
        if k >= 1 { return (0, 0, 0, 1) }
        return (
            (1 - red - k) / (1 - k),
            (1 - green - k) / (1 - k),
            (1 - blue - k) / (1 - k),
            k
        )
    }

    private static func clamp01(_ v: Double) -> Double {
        min(max(v, 0), 1)
    }
}
