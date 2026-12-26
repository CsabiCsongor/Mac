# Keyboard

A native macOS system-wide keyboard remapper designed with **macOS Liquid Glass** aesthetics. Customize character combos, swap physically swapped keys, and configure Windows-style `Control` action shortcuts across **any keyboard layout** (English, Hungarian, German, ISO, ANSI, and more).

## Features

- **100% Native macOS Liquid Glass UI**: Built with macOS 26+ native SwiftUI `.glassEffect()` translucent capsules and floating panes over an edge-to-edge vibrant window background (with `.ultraThinMaterial` fallback on macOS 15).
- **Works with Any Keyboard Layout**: Dynamically reads your active macOS input source (Hungarian QWERTZ, English US/UK, German, French, etc.) via Carbon `UCKeyTranslate` and updates live when you switch layouts. Supports both **Physical Key** and **Layout Character** matching.
- **3 Mapping Types**:
  - **Characters & Symbols**: Map any modifier + key combo to any character or text — e.g. Windows-style `Right ⌥ (AltGr) + V` → `@` instead of `⌥ + Q`, plus brackets `[ ] { }`, `\`, `|`, `#`, `&`, `€`, `<`, `>`, etc. Distinguishes **Right Option (AltGr)** from **Left Option**.
  - **Key Swaps & Remaps**: Fix physically swapped keys in one rule (e.g. bidirectional `Y ⇄ Z` or `0 ⇄ Í`), or create one-way key remaps while preserving Shift, Caps Lock, and modifier keys automatically.
  - **Action Shortcuts**: Map Windows-style combinations like `Ctrl + C` → `⌘C` (Copy), `Ctrl + V` → `⌘V` (Paste), `Ctrl + X` → `⌘X` (Cut), `Ctrl + A` → `⌘A` (Select All), `Ctrl + Z` → `⌘Z` (Undo), `Ctrl + Y` → `⌘⇧Z` (Redo), `Ctrl + S` → `⌘S` (Save), `Ctrl + F` → `⌘F` (Find), `Ctrl + ←/→` → word navigation (with Shift pass-through for text selection), or any custom shortcut.
- **Interactive Visual Keyboard**: Renders your live macOS layout (including ISO keys), highlights mapped keys, lights up keys as you press them, and lets you click any key to map or swap it.
- **Built-in Live Tester**: Scratchpad + real-time Event Inspector showing exact input, matched rule, and output sent.
- **Per-App Exceptions**: Optionally skip Action Shortcuts in Terminal / iTerm2 / Warp so `Ctrl + C` keeps interrupting commands while symbol combos and key swaps stay active.
- **Menu Bar Companion & JSON Import/Export**: Keeps remapping active in the menu bar when you close the window, auto-saves your configuration, and supports JSON backup/restore.

## Requirements

- macOS 15.0+ (macOS 26.0+ recommended for full native Liquid Glass effects)
- Swift 6.0+ (Xcode or macOS Command Line Tools)
- **Accessibility** permission in *System Settings → Privacy & Security → Accessibility* so Keyboard can intercept and remap keystrokes system-wide.

## Build & Run

Run directly with Swift Package Manager:

```bash
cd keyboard
swift run
```

Or build a standalone macOS `.app` bundle (and optionally install into `/Applications`):

```bash
cd keyboard
chmod +x scripts/build-app.sh
./scripts/build-app.sh
# or install to /Applications:
./scripts/build-app.sh --install
```
