// WordLens — double-click any word on your Mac to see its meaning.
// Uses the built-in macOS Dictionary (works offline).

import Cocoa
import CoreServices
import ApplicationServices

// A floating panel that never steals focus from the app you're reading in.
final class DefinitionPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: DefinitionPanel!
    private var textView: NSTextView!
    private var scrollView: NSScrollView!
    private var enabled = true
    private var monitors: [Any] = []
    private var lookupInProgress = false

    private let panelWidth: CGFloat = 380
    private let maxPanelHeight: CGFloat = 320

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupPanel()

        // Ask for Accessibility permission (needed to read the selected word).
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)

        if let m = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp, handler: { [weak self] e in
            self?.handleMouseUp(e)
        }) { monitors.append(m) }

        // Any click / key / scroll elsewhere closes the popup.
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown, .scrollWheel], handler: { [weak self] _ in
            guard let self, !self.lookupInProgress else { return }
            self.hidePanel()
        }) { monitors.append(m) }
    }

    // MARK: Menu bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let img = NSImage(systemSymbolName: "character.book.closed", accessibilityDescription: "WordLens") {
            statusItem.button?.image = img
        } else {
            statusItem.button?.title = "📖"
        }
        let menu = NSMenu()
        let toggle = NSMenuItem(title: "Enabled (double-click a word)", action: #selector(toggleEnabled(_:)), keyEquivalent: "")
        toggle.state = .on
        toggle.target = self
        menu.addItem(toggle)
        let perm = NSMenuItem(title: "Open Accessibility Settings…", action: #selector(openAccessibility), keyEquivalent: "")
        perm.target = self
        menu.addItem(perm)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit WordLens", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func toggleEnabled(_ sender: NSMenuItem) {
        enabled.toggle()
        sender.state = enabled ? .on : .off
        if !enabled { hidePanel() }
    }

    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    // MARK: Popup panel

    private func setupPanel() {
        panel = DefinitionPanel(contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: 200),
                                styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let blur = NSVisualEffectView()
        blur.material = .popover
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 12
        blur.layer?.masksToBounds = true
        panel.contentView = blur

        scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 14, height: 12)
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.textContainer?.widthTracksTextView = true
        scrollView.documentView = textView

        blur.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: blur.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: blur.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: blur.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: blur.bottomAnchor),
        ])
    }

    private func hidePanel() {
        if panel.isVisible { panel.orderOut(nil) }
    }

    private func showPanel(word: String, definition: String?, at mouse: NSPoint) {
        textView.textStorage?.setAttributedString(format(word: word, definition: definition))

        // Size the panel to fit the text (up to a max height, then scroll).
        textView.frame = NSRect(x: 0, y: 0, width: panelWidth, height: 10)
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
        let used = textView.layoutManager?.usedRect(for: textView.textContainer!).height ?? 100
        let height = min(maxPanelHeight, used + textView.textContainerInset.height * 2 + 4)

        // Place just below the cursor, kept on screen.
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main!
        let vis = screen.visibleFrame
        var origin = NSPoint(x: mouse.x - 20, y: mouse.y - height - 18)
        if origin.y < vis.minY { origin.y = mouse.y + 18 }            // flip above cursor
        origin.x = max(vis.minX + 8, min(origin.x, vis.maxX - panelWidth - 8))
        origin.y = max(vis.minY + 8, min(origin.y, vis.maxY - height - 8))

        panel.setFrame(NSRect(x: origin.x, y: origin.y, width: panelWidth, height: height), display: true)
        textView.scrollToBeginningOfDocument(nil)
        panel.orderFrontRegardless()
    }

    // MARK: Double-click handling

    private func handleMouseUp(_ event: NSEvent) {
        guard enabled, event.clickCount == 2 else { return }
        let mouse = NSEvent.mouseLocation
        lookupInProgress = true
        // Give the app a moment to finish selecting the word.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.readSelection { text in
                guard let self else { return }
                self.lookupInProgress = false
                guard let word = Self.cleanWord(text) else { return }
                self.showPanel(word: word, definition: Self.define(word), at: mouse)
            }
        }
    }

    /// Try Accessibility first (no side effects); fall back to Cmd+C with clipboard restore.
    private func readSelection(_ completion: @escaping (String?) -> Void) {
        if let t = selectedTextViaAccessibility(), !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            completion(t)
            return
        }
        selectedTextViaCopy(completion)
    }

    private func selectedTextViaAccessibility() -> String? {
        let system = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let el = focused, CFGetTypeID(el) == AXUIElementGetTypeID() else { return nil }
        var selected: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el as! AXUIElement, kAXSelectedTextAttribute as CFString, &selected) == .success
        else { return nil }
        return selected as? String
    }

    private func selectedTextViaCopy(_ completion: @escaping (String?) -> Void) {
        let pb = NSPasteboard.general
        // Save current clipboard so we can put it back.
        let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types { if let d = item.data(forType: type) { copy.setData(d, forType: type) } }
            return copy
        }
        let before = pb.changeCount

        let src = CGEventSource(stateID: .combinedSessionState)
        let cKey: CGKeyCode = 8
        let down = CGEvent(keyboardEventSource: src, virtualKey: cKey, keyDown: true)
        let up = CGEvent(keyboardEventSource: src, virtualKey: cKey, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            var text: String?
            if pb.changeCount != before {
                text = pb.string(forType: .string)
                pb.clearContents()
                if !saved.isEmpty { pb.writeObjects(saved) }
            }
            completion(text)
        }
    }

    // MARK: Dictionary

    static func cleanWord(_ raw: String?) -> String? {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        s = s.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols).union(.whitespacesAndNewlines))
        guard !s.isEmpty, s.count <= 40,
              s.split(separator: " ").count <= 3,
              s.rangeOfCharacter(from: .letters) != nil,
              !s.contains("\n") else { return nil }
        return s
    }

    static func define(_ word: String) -> String? {
        let ns = word as NSString
        guard let def = DCSCopyTextDefinition(nil, word as CFString, CFRangeMake(0, ns.length)) else { return nil }
        return def.takeRetainedValue() as String
    }

    private func format(word: String, definition: String?) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let title: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 17), .foregroundColor: NSColor.labelColor]
        let body: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor]
        let dim: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.secondaryLabelColor]

        out.append(NSAttributedString(string: word + "\n", attributes: title))

        guard var text = definition else {
            out.append(NSAttributedString(string: "No definition found.", attributes: dim))
            return out
        }

        // The raw definition is one long line; add some line breaks to make it readable.
        let rules: [(String, String)] = [
            (#"\s+(noun|verb|adjective|adverb|pronoun|preposition|conjunction|exclamation|determiner|abbreviation|prefix|suffix)\b"#, "\n\n$1"),
            (#"\s+(PHRASES|PHRASAL VERBS|DERIVATIVES|ORIGIN|USAGE)\b"#, "\n\n$1"),
            (#"\s+(\d{1,2}) (?=[a-z(\[])"#, "\n$1. "),
            (#"\s+▸\s*"#, "\n   ▸ "),
        ]
        for (pattern, replacement) in rules {
            text = text.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        out.append(NSAttributedString(string: text, attributes: body))
        return out
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // menu-bar only, no Dock icon
app.run()
