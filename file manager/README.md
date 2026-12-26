# File Manager

A native macOS file manager designed with **macOS Liquid Glass** aesthetics and **Windows File Explorer** layout and workflow ergonomics.

## Design Philosophy

- **100% Native macOS Liquid Glass Look**: Uses macOS 26+ native SwiftUI `.glassEffect()` translucent capsules and floating panes over an edge-to-edge vibrant window background (with a polished `.ultraThinMaterial` fallback on macOS 15), native SF Symbols, system file icons (`NSWorkspace`), and Quick Look (`QLPreviewPanel`).
- **Windows File Explorer Layout & Behavior**: Familiar top-to-bottom workspace structure and muscle memory—multi-tab header, Back/Forward/Up navigation, clickable breadcrumb + editable path address bar, inline search, command toolbar, Quick Access & expandable folder tree with drive capacity bars, sortable Details view with folders-first sorting, right-hand Details/Preview pane, and bottom status bar.

## Features

- **Liquid Glass Multi-Tab Browsing**: Open, switch, and close tabs (`⌘T` / `⌘W`), or right-click any folder to open in a new tab.
- **Navigation & Editable Address Bar**:
  - Back (`⌘[`), Forward (`⌘]`), Up (`Backspace` or `⌘↑`), Refresh (`F5` or `⌘R`).
  - Clickable breadcrumbs that turn into an editable path field (supports `~` expansion) on click or `⌘L`.
  - Inline live search with optional recursive subfolder search.
- **Windows-Style File Operations**:
  - True **Cut & Paste** (`⌘X` → `⌘V`) with dimmed cut-item visual feedback.
  - **Copy & Paste** (`⌘C` → `⌘V`) with automatic ` - Copy` conflict naming and macOS Finder clipboard interop.
  - **New** menu for Folders, Text Documents (`.txt`), Markdown (`.md`), and Shell Scripts (`.sh`).
  - **Rename** via `F2` or the command bar.
  - **Move to Trash** (`Delete` / `⌘Backspace`) and **Permanent Delete** (`Shift+Delete` with confirmation).
  - **Drag & Drop** files onto folders or Quick Access targets to move them.
  - **Open in Terminal**, **Copy as Path**, **Duplicate** (`⌘D`), **Show in Finder**, and **Quick Look** (`Space`).
- **5 Explorer View Modes**: Details (default), Large Icons, Medium Icons, List, and Tiles.
- **Navigation Pane & Details/Preview Pane**:
  - Left pane with Quick Access, mounted volumes with storage usage bars, and an expandable folder tree.
  - Right pane with live image/text previews, file metadata, and quick actions.
- **Live Directory Watching**: Automatically refreshes when files change on disk.

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `Return` / `Enter` | Open selected file or folder |
| `Backspace` / `⌘↑` | Go up to parent folder |
| `F2` | Rename selected item |
| `F5` / `⌘R` | Refresh current folder |
| `Space` | Quick Look preview |
| `Delete` / `⌘Backspace` | Move selected items to Trash |
| `Shift+Delete` | Permanently delete selected items |
| `⌘X` / `⌘C` / `⌘V` | Cut / Copy / Paste |
| `⌘D` | Duplicate selected items |
| `⌘L` | Focus & edit path in Address Bar |
| `⌘T` / `⌘W` | New Tab / Close Tab |
| `⌘[` / `⌘]` | Back / Forward |
| `⌘⇧N` | New Folder |
| `⌘⇧.` | Toggle Hidden Files |
| `⌘⌥S` / `⌘⌥P` | Toggle Navigation Pane / Details Pane |

## Requirements

- macOS 15.0+ (macOS 26.0+ recommended for full native Liquid Glass effects)
- Swift 6.0+ (Xcode or macOS Command Line Tools)

## Build & Run

Run directly with Swift Package Manager:

```bash
cd "file manager"
swift run
```

Or build a standalone macOS `.app` bundle and install it into `/Applications`:

```bash
cd "file manager"
chmod +x scripts/build-app.sh
./scripts/build-app.sh --install
```
