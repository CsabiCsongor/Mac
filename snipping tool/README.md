# Snipping Tool

A native macOS screen capture and markup utility designed with **macOS Liquid Glass** aesthetics and **Windows Snipping Tool** workflow ergonomics.

## Design Philosophy

- **100% Native macOS Liquid Glass Look**: Uses macOS 26+ native SwiftUI `.glassEffect()` translucent capsules and floating panes over an edge-to-edge vibrant window background (with a polished `.ultraThinMaterial` fallback on macOS 15), native SF Symbols, and a floating glass capture toolbar.
- **Explicit Manual Save (Never Auto-Saves)**: Just like the classic Windows Snipping Tool, captured snips live strictly in memory. Nothing is ever written to disk unless you explicitly click **Save** (`⌘S`). If you close the app, discard the snip, or take a new snip without clicking Save, no file is created.

## Features

- **One-Click Capture (Zero Keyboard Needed)**:
  - **Menu Bar Scissors Icon**: Single left-click the scissors icon in the macOS menu bar to freeze the screen and start snipping immediately. Right-click for mode selection, opening the window, or quitting.
  - **Instant Capture on Launch / Dock Click**: Clicking `Snipping Tool` in Applications or the Dock immediately enters snip capture mode (can be toggled in the Menu Bar right-click menu). Closing the window discards any unsaved snip and keeps the app ready in the Menu Bar.
- **4 Windows-Style Snip Modes**:
  - **Rectangle**: Drag to select any rectangular region with live pixel dimension readout.
  - **Window**: Hover over any on-screen window to highlight it with a glass border and click to capture.
  - **Full Screen**: Capture an entire display in one click.
  - **Freeform**: Draw a freehand lasso shape and clip the screenshot with a transparent background.
- **Capture Delay Timer**: Choose `No delay`, `3s`, `5s`, or `10s` with a floating Liquid Glass countdown HUD.
- **Built-in Markup & Editing**:
  - **Pen**, **Highlighter**, **Arrow**, **Rectangle**, and **Eraser** tools with customizable ink colors and stroke widths.
  - **Interactive Crop** with corner resize handles and Apply / Cancel controls.
  - **Undo / Redo** (`⌘Z` / `⌘⇧Z`) and **Clear All Markup**.
- **Clipboard & Manual Save Workflow**:
  - Optional **Auto-copy** to clipboard (enabled by default) so you can paste snips immediately without saving a file.
  - Explicit **Save** (`⌘S`) and **Save As** (`⌘⇧S`) supporting **PNG**, **JPEG**, and **TIFF**.
  - **Discard** (`⌘⌫`) to clear the current snip without saving.
  - Live status bar showing `Unsaved snip — click Save to keep` vs `Saved: filename.png`.

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘N` | Start a new snip |
| `Esc` | Cancel active screen capture |
| `⌘C` | Copy snip (with markup) to clipboard |
| `⌘S` | Save snip to disk |
| `⌘⇧S` | Save As… |
| `⌘⌫` | Discard current snip without saving |
| `⌘Z` / `⌘⇧Z` | Undo / Redo markup |
| `⌘+` / `⌘-` / `⌘0` | Zoom In / Zoom Out / Fit to Window |

## Requirements

- macOS 15.0+ (macOS 26.0+ recommended for full native Liquid Glass effects)
- Swift 6.0+ (Xcode or macOS Command Line Tools)
- **Screen Recording** permission in *System Settings → Privacy & Security → Screen & System Audio Recording* for the full Liquid Glass selection overlay (a built-in macOS system capture fallback is also included and still never writes to disk).

## Build & Run

Run directly with Swift Package Manager:

```bash
cd "snipping tool"
swift run
```

Or build a standalone macOS `.app` bundle and install it into `/Applications`:

```bash
cd "snipping tool"
chmod +x scripts/build-app.sh
./scripts/build-app.sh --install
```
