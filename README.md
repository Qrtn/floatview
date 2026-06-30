# floatview

A tiny macOS CLI that pops up a **floating, always-on-top, read-only text viewer**
— and, crucially, one that **stays on top of full-screen apps** (Skim's
presentation mode, Keynote, full-screen video, etc.) without stealing focus or
changing the menu bar.

It's one Swift file, no app bundle, no Dock icon.

```sh
floatview ~/notes.md
```

![what it does](https://img.shields.io/badge/macOS-13%2B-black) — reads a file,
shows it in a borderless dark panel that hovers above everything, then returns
your shell prompt immediately (it backgrounds itself).

## Why this exists

macOS has no built-in "keep this window on top." The popular pin utilities use a
plain floating window, which **loses to full-screen apps** — the window vanishes
the moment you switch to Skim/Keynote in full screen. Getting a window to render
*over another app's full-screen Space* turns out to hinge on three specific
things (see [How it works](#how-it-works)). This is the minimal viewer that gets
them all right.

## Install

Requires the Swift toolchain (Xcode or Command Line Tools).

```sh
git clone https://github.com/Qrtn/floatview
cd floatview
make install          # builds and installs to /opt/homebrew/bin/floatview
```

Install elsewhere with `make install PREFIX=/usr/local`.

## Usage

```sh
floatview <file>      # view a file in a floating window
floatview             # show the built-in help text
```

- **Move it:** drag the dark header (or any empty area).
- **Resize it:** drag an edge.
- **Close it:** click the ✕ in the header.

### Options (environment variables)

| Variable           | Effect                                                                 |
| ------------------ | ---------------------------------------------------------------------- |
| `FLOATVIEW_SCREEN` | Monitor index to open on (`0`, `1`, …). Default: the screen under the mouse. |
| `FLOATVIEW_LEVEL`  | Override the window level (raw `NSWindow.Level`). Default: `1000` (`.screenSaver`). |
| `FLOATVIEW_LOG`    | Path to write lifecycle/debug logs to.                                 |
| `FLOATVIEW_FG`     | If set, runs in the foreground instead of self-backgrounding.          |

Multi-monitor note: macOS gives each display its own Spaces, so a window only
overlays the full-screen Space on the display its frame sits on. Put your mouse
on the target monitor before launching, or use `FLOATVIEW_SCREEN`.

## How it works

The window is an `NSPanel` configured to win against full-screen apps. Three
things matter, and getting any one wrong makes it fail:

1. **Borderless, non-activating panel.** `styleMask = [.borderless,
   .nonactivatingPanel, .resizable]`. A *titled* or *utility* panel has its
   level managed by AppKit and clamped back down — so a high level never sticks.
2. **`.screenSaver` window level (1000).** `.floating` (3) is too low and loses
   to full-screen apps; `maximumWindow` is too high and isn't drawn into
   full-screen Spaces at all. **And do _not_ set `panel.isFloatingPanel = true`**
   — it silently forces the level back to `.floating`, which was the single
   sneakiest bug while building this.
3. **Space-joining collection behavior + accessory policy.**
   `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`
   lets the panel ride into other apps' full-screen Spaces, and
   `NSApp.setActivationPolicy(.accessory)` makes it a focus-respecting agent app
   (no Dock icon, never takes the menu bar) — the runtime equivalent of
   `LSUIElement`, so no `.app` bundle is required.

## Credits

The full-screen-overlay recipe was reverse-engineered from
[Textream](https://github.com/f/textream) and
[NotchPrompter](https://github.com/iakshayvj/NotchPrompter). Thanks to both.

## License

MIT — see [LICENSE](LICENSE).
