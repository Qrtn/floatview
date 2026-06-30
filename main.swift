import Cocoa

// Floating, always-on-top, read-only text viewer.
// Panel config matches Textream exactly (the thing that floats over Skim's
// presentation window): a BORDERLESS .nonactivatingPanel at .screenSaver level
// with [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary], run as .accessory.
// A titled/utilityWindow panel gets its level clamped by AppKit, which is why
// the earlier version sat at .floating (layer 3) and lost to Skim.

func fvlog(_ s: String) {
    let path = ProcessInfo.processInfo.environment["FLOATVIEW_LOG"] ?? ""
    guard !path.isEmpty else { return }
    let line = s + "\n"
    if let fh = FileHandle(forWritingAtPath: path) {
        fh.seekToEndOfFile(); fh.write(line.data(using: .utf8)!); fh.closeFile()
    } else {
        try? line.write(toFile: path, atomically: true, encoding: .utf8)
    }
}

// Background view that lets the whole window be dragged from empty areas.
final class DragView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: NSPanel!
    var textView: NSTextView!
    var titleLabel: NSTextField!
    private var loadedFile = false
    private let headerH: CGFloat = 28

    func applicationWillFinishLaunching(_ note: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildPanel()
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        if !loadedFile {
            let args = CommandLine.arguments
            if args.count > 1 {
                loadFile(args[1])
            } else {
                setContent(title: "FloatView",
                           text: "FloatView — a floating text viewer.\n\nOpen a file with:  floatview /path/to/file.md")
            }
        }
        showPanel()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        loadFile(url.path)
        loadedFile = true
        showPanel()
    }

    // MARK: screen selection

    private func preferredScreen() -> NSScreen? {
        if let e = ProcessInfo.processInfo.environment["FLOATVIEW_SCREEN"],
           let i = Int(e), i >= 0, i < NSScreen.screens.count {
            return NSScreen.screens[i]
        }
        let m = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(m, $0.frame, false) }) ?? NSScreen.main
    }

    private func reposition() {
        guard let s = preferredScreen() else { return }
        let vf = s.visibleFrame
        let f = panel.frame
        panel.setFrameOrigin(NSPoint(x: vf.midX - f.width / 2, y: vf.midY - f.height / 2))
    }

    // MARK: panel

    private func buildPanel() {
        let w: CGFloat = 560, h: CGFloat = 420
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: w, height: h),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered, defer: false)

        if let e = ProcessInfo.processInfo.environment["FLOATVIEW_LEVEL"], let v = Int(e) {
            panel.level = NSWindow.Level(rawValue: v)
        } else {
            panel.level = .screenSaver
        }
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        // NOTE: do NOT set panel.isFloatingPanel = true — it forces the level back
        // to .floating (3), clobbering .screenSaver. Textream omits it for this reason.
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        fvlog("buildPanel level.rawValue=\(panel.level.rawValue)")

        let container = DragView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor(calibratedWhite: 0.11, alpha: 0.96).cgColor
        container.layer?.cornerRadius = 10
        container.layer?.masksToBounds = true
        container.autoresizingMask = [.width, .height]

        let close = NSButton(frame: NSRect(x: 9, y: h - headerH + 5, width: 18, height: 18))
        close.isBordered = false
        close.bezelStyle = .regularSquare
        close.attributedTitle = NSAttributedString(string: "✕", attributes: [
            .foregroundColor: NSColor(calibratedWhite: 0.75, alpha: 1),
            .font: NSFont.systemFont(ofSize: 12, weight: .bold)])
        close.target = self
        close.action = #selector(closeApp)
        close.autoresizingMask = [.minYMargin]
        container.addSubview(close)

        titleLabel = NSTextField(labelWithString: "FloatView")
        titleLabel.frame = NSRect(x: 34, y: h - headerH + 6, width: w - 68, height: 16)
        titleLabel.font = .systemFont(ofSize: 11, weight: .medium)
        titleLabel.textColor = NSColor(calibratedWhite: 0.7, alpha: 1)
        titleLabel.alignment = .center
        titleLabel.backgroundColor = .clear
        titleLabel.isBordered = false
        titleLabel.autoresizingMask = [.width, .minYMargin]
        container.addSubview(titleLabel)

        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: w, height: h - headerH))
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.autoresizingMask = [.width, .height]

        let tv = NSTextView(frame: scroll.bounds)
        tv.isEditable = false
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.textColor = NSColor(calibratedWhite: 0.93, alpha: 1)
        tv.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        tv.textContainerInset = NSSize(width: 10, height: 8)
        tv.minSize = NSSize(width: 0, height: 0)
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        scroll.documentView = tv
        textView = tv
        container.addSubview(scroll)

        panel.contentView = container
        reposition()
    }

    @objc private func closeApp() { NSApp.terminate(nil) }

    private func loadFile(_ path: String) {
        let p = (path as NSString).expandingTildeInPath
        let title = (p as NSString).lastPathComponent
        let text: String
        if let s = try? String(contentsOfFile: p, encoding: .utf8) {
            text = s
        } else if let d = FileManager.default.contents(atPath: p),
                  let s = String(data: d, encoding: .utf8) {
            text = s
        } else {
            text = "Could not read file:\n\(p)"
        }
        setContent(title: title, text: text)
    }

    private func setContent(title: String, text: String) {
        titleLabel?.stringValue = title
        textView?.string = text
        textView?.scrollToBeginningOfDocument(nil)
    }

    private func showPanel() {
        reposition()
        panel.orderFrontRegardless()
        fvlog("showPanel frame=\(panel.frame) level=\(panel.level.rawValue) screen=\(preferredScreen()?.frame ?? .zero)")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}

// Self-detach: re-launch a background copy and exit, so the shell prompt
// returns immediately without needing `&` or a wrapper. The child sets
// FLOATVIEW_FG=1 so it skips this and proceeds to run the UI.
if ProcessInfo.processInfo.environment["FLOATVIEW_FG"] == nil {
    let exe = Bundle.main.executablePath ?? CommandLine.arguments[0]
    let child = Process()
    child.executableURL = URL(fileURLWithPath: exe)
    child.arguments = Array(CommandLine.arguments.dropFirst())
    var env = ProcessInfo.processInfo.environment
    env["FLOATVIEW_FG"] = "1"
    child.environment = env
    child.standardOutput = FileHandle.nullDevice
    child.standardError = FileHandle.nullDevice
    do { try child.run(); exit(0) } catch { /* fall through and run in foreground */ }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
