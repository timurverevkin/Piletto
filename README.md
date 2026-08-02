<div align="center">

<img src="Asset/OS.png" width="120">

# Piletto.

**Sample the screen. Keep the color.**\
A native macOS color library — eyedropper, palettes, and codes in one quiet workspace.

[![macOS](https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white)](Package.swift)
[![Swift](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org)
[![Download](https://img.shields.io/badge/Download-DMG-brightgreen?style=flat-square)](https://github.com/timurverevkin/Piletto/releases/download/Release/Piletto-1.0.1.dmg)

**As featured on**

[![Awesome Swift macOS Apps](https://img.shields.io/github/stars/jaywcjlove/awesome-swift-macos-apps?style=flat-square&logo=github&label=awesome-swift-macos-apps&color=f0a500)](https://github.com/jaywcjlove/awesome-swift-macos-apps)
</div>

<p align="center">
  <img src="Asset/Readme.png" width="900" alt="Piletto screenshot">
</p>

Piletto is a native macOS app for designers who live in color — sampling from the screen, naming what matters, and copying the exact code the next tool needs.

It is local-first. Your palettes and swatches live on your Mac in `~/Documents/Piletto`. Optional on-device MLX can turn a word or mood into a palette — no cloud login wall.

---

### The idea

Most color tools start with a picker dialog. Piletto starts with a library.

You sample a pixel when it catches your eye. It lands in the palette you’re working in. Codes are one click away — HEX, RGB, HSB, HSL, CMYK, LAB — without opening a second panel of guilt.

---

### What you get

**Library that feels like a desk**  
Sidebar for All / Recent and named palettes. Center grid of swatches. Inspector with preview, codes, metadata, and notes. Search with `⌘F`.

**Eyedropper when you need it**  
Sample from the Dock app, the menu bar extra, or the hotkey (`⌘⇧C` by default). Last color stays one click away in the menu bar.

**Codes that travel**  
Copy HEX / RGB / HSB / HSL / CMYK / LAB. CMYK can use a chosen ICC profile. Default copy format lives in Settings.

**Palettes from association**  
Point Piletto at a local MLX model folder and generate a palette from a word or phrase — offline, on this Mac.

**macOS as the surface**  
Dock library window, menu bar sample agent, Open at Login, English / Русский on first launch.

---

### Install

Download the latest `.dmg` from [Releases](https://github.com/timurverevkin/Piletto/releases) (macOS 14+).

1. Open the DMG and drag **Piletto** into Applications  
2. First launch: right-click → **Open** (once, if Gatekeeper asks)  
3. Choose English or Русский  

Library lives under your Documents Piletto folder — yours, offline.

Build from this repo:

```bash
./Scripts/build.sh          # → .build/Piletto.app
./Scripts/make-dmg.sh       # → .build/Piletto-1.0.1.dmg
```

---

### Build from source

```bash
./Scripts/build.sh release
open .build/Piletto.app
```

Packaging helpers live in `Scripts/` (`build.sh`, `make-dmg.sh`, `prepare-icons.sh`). Core sampling and library need no API keys; association palettes use a local MLX model you select in Settings.

---

### Shape of the code

| Area | Role |
|------|------|
| `App/` | SwiftUI entry, language gate, app state |
| `Library/` | Three-column library, swatches, association sheet |
| `MenuBar/` | Quick sample + last color |
| `Settings/` | Hotkey, formats, ICC, local model |
| `Services/` | Sampler, clipboard, library store, MLX, ICC |
| `Models/` | Palettes, swatches, filters, formats |
| `Localization/` | EN / RU strings |

Data: `~/Documents/Piletto/library.json`.

---

### Principles

1. **Sample is the front door.** The library is home.
2. **Local beats clever.** Cloud is not the default tax.
3. **One job per surface.** The first viewport is not a dashboard.
4. **Codes should be boring.** Copy once, paste anywhere.

---

*Open. Sample. Keep the color.*
