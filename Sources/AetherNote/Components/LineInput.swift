import AppKit
import SwiftUI

enum InputMode { case compose, edit }

final class LineTextView: NSTextView {
    var mode: InputMode = .compose
    var submit: (() -> Void)?
    var cancel: (() -> Void)?
    var onPasteImage: ((NSImage) -> Void)?
    private var focusObserver: NSObjectProtocol?
    private var needsInitialFocus = true
    var lastFocusToken: Int = -1

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let focusObserver { NotificationCenter.default.removeObserver(focusObserver); self.focusObserver = nil }
        guard let window, needsInitialFocus else { return }
        focusObserver = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
            self?.focusInitially()
        }
        DispatchQueue.main.async { [weak self] in self?.focusInitially() }
    }

    func requestFocus(token: Int) {
        guard token != lastFocusToken else { return }
        lastFocusToken = token
        needsInitialFocus = true
        DispatchQueue.main.async { [weak self] in self?.focusInitially() }
    }

    private func focusInitially() {
        guard needsInitialFocus, let window, window.isKeyWindow else { return }
        if window.makeFirstResponder(self) {
            needsInitialFocus = false
            if mode == .edit { setSelectedRange(NSRange(location: (string as NSString).length, length: 0)) }
            if let focusObserver { NotificationCenter.default.removeObserver(focusObserver); self.focusObserver = nil }
        }
    }

    deinit { if let focusObserver { NotificationCenter.default.removeObserver(focusObserver) } }

    override func paste(_ sender: Any?) {
        if let onPasteImage,
           let images = NSPasteboard.general.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
           let first = images.first,
           NSPasteboard.general.string(forType: .string) == nil {
            onPasteImage(first)
            return
        }
        super.paste(sender)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 && !hasMarkedText() {
            cancel?()
            return
        }
        if event.keyCode == 36 || event.keyCode == 76 {
            if !hasMarkedText() {
                switch mode {
                case .compose:
                    if !event.modifierFlags.contains(.shift) { submit?(); return }
                case .edit:
                    if event.modifierFlags.contains(.command) { submit?(); return }
                }
            }
        }
        super.keyDown(with: event)
    }
}

/// Borderless, native AppKit text input for direct inline page writing and editing.
struct LineInput: NSViewRepresentable {
    @Binding var text: String
    var label: String
    var mode: InputMode = .compose
    var fontSize: CGFloat = 15
    var inset: NSSize = NSSize(width: 0, height: 4)
    var focusToken: Int = 0
    var submit: () -> Void
    var cancel: (() -> Void)? = nil
    var onPasteImage: ((NSImage) -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        let view = LineTextView()
        view.isRichText = false
        view.font = .systemFont(ofSize: fontSize)
        view.drawsBackground = false
        view.textColor = .labelColor
        view.insertionPointColor = .controlAccentColor
        view.textContainerInset = inset
        view.textContainer?.lineFragmentPadding = 0
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.allowsUndo = true
        view.delegate = context.coordinator
        view.mode = mode
        view.submit = submit
        view.cancel = cancel
        view.onPasteImage = onPasteImage
        view.lastFocusToken = focusToken
        view.setAccessibilityLabel(label)
        view.setAccessibilityIdentifier(mode == .compose ? "entry-input" : "entry-edit-input")
        scroll.documentView = view
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? LineTextView else { return }
        context.coordinator.parent = self
        view.mode = mode
        view.submit = submit
        view.cancel = cancel
        view.onPasteImage = onPasteImage
        view.font = .systemFont(ofSize: fontSize)
        view.textContainerInset = inset
        view.setAccessibilityLabel(label)
        view.setAccessibilityIdentifier(mode == .compose ? "entry-input" : "entry-edit-input")
        view.appearance = NSAppearance(named: context.environment.colorScheme == .dark ? .darkAqua : .aqua)
        if view.string != text && !view.hasMarkedText() {
            view.string = text
        }
        view.requestFocus(token: focusToken)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: LineInput
        init(_ parent: LineInput) { self.parent = parent }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            parent.text = view.string
        }
    }
}
