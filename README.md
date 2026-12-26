# Mac

A collection of native **macOS Liquid Glass** utilities designed around familiar **Windows** workflow ergonomics.

All apps are built natively in Swift & SwiftUI for macOS 15.0+ (with full `.glassEffect()` Liquid Glass styling on macOS 26.0+).

## Applications

### 1. [File Manager](file%20manager/README.md)
A native macOS file manager combining Liquid Glass aesthetics with Windows File Explorer layout and muscle memory.
- Multi-tab browsing (`⌘T` / `⌘W`), clickable breadcrumbs + editable address bar (`⌘L`), and inline search.
- True **Cut & Paste** (`⌘X` → `⌘V`), `F2` rename, `Space` Quick Look, `Shift+Delete` permanent delete, and 5 Explorer view modes.
- Left navigation pane with Quick Access, drive capacity bars, expandable folder tree, and right-hand Details/Preview pane.

### 2. [Keyboard](keyboard/README.md)
A system-wide keyboard remapper for any macOS keyboard layout (Hungarian, English, German, ISO, ANSI, etc.).
- **Characters & Symbols**: Map modifier + key combos (distinguishing Right Option / AltGr from Left Option), e.g., `Right ⌥ + V` → `@`.
- **Key Swaps & Remaps**: Fix physically swapped keys (e.g. `Y ⇄ Z` or `0 ⇄ Í`) in a single rule.
- **Action Shortcuts**: Configure Windows-style `Ctrl + C/V/X/A/Z/Y/S/F` shortcuts with per-app exceptions (e.g., Terminal / iTerm2).
- Interactive visual keyboard, live Event Inspector, menu bar companion, and JSON import/export.

### 3. [Snipping Tool](snipping%20tool/README.md)
A screen capture and markup utility that mirrors the Windows Snipping Tool workflow and **never auto-saves** to disk.
- **4 Snip Modes**: Rectangle, Window, Full Screen, and Freeform, plus an optional capture delay timer (`3s` / `5s` / `10s`).
- **Built-in Markup**: Pen, Highlighter, Arrow, Rectangle, Eraser, interactive Crop, and Undo/Redo.
- **Manual Save & Auto-Copy**: Snips live in memory and auto-copy to the clipboard; files are only written when you explicitly click **Save** (`⌘S`).

---

## Download

Pre-built `.app` bundles for all three applications are available on the [GitHub Releases](https://github.com/CsabiCsongor/Mac/releases/latest) page:

- `File-Manager.app.zip`
- `Keyboard.app.zip`
- `Snipping-Tool.app.zip`

### Installation
1. Download the `.zip` archive(s) from [Releases](https://github.com/CsabiCsongor/Mac/releases/latest).
2. Unzip and drag the `.app` bundle(s) into your `/Applications` folder.
3. Because these apps are not notarized with an Apple Developer ID, on first launch you may need to right-click the app → **Open**, or allow it in **System Settings → Privacy & Security**.

---

## Requirements & Permissions

- **macOS 15.0+** (macOS 26.0+ recommended for native Liquid Glass effects)
- **Swift 6.0+** (only required when building from source)
- **Keyboard** requires **Accessibility** permission (*System Settings → Privacy & Security → Accessibility*) to remap keystrokes system-wide.
- **Snipping Tool** requires **Screen Recording** permission (*System Settings → Privacy & Security → Screen & System Audio Recording*) for the Liquid Glass capture overlay.

---

## Build from Source

Each application is a standalone Swift Package with a `scripts/build-app.sh` bundler script:

```bash
# File Manager
cd "file manager" && ./scripts/build-app.sh --install

# Keyboard
cd "keyboard" && ./scripts/build-app.sh --install

# Snipping Tool
cd "snipping tool" && ./scripts/build-app.sh --install
```

Omit `--install` to build the `.app` bundle into each project's `dist/` directory without copying it to `/Applications`.
