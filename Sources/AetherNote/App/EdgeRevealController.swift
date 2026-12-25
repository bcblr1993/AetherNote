import AppKit

/// Tracks top-edge hover reveal and delayed auto-hide for the floating clothesline panel.
@MainActor
final class EdgeRevealController {
    private var mouseMonitor: Any?
    private var localMonitor: Any?
    private var hideWork: DispatchWorkItem?
    private var edgeWork: DispatchWorkItem?
    private var lastEdge = Date.distantPast
    var menuTracking = false

    private let onMouseMoved: () -> Void

    init(onMouseMoved: @escaping () -> Void) {
        self.onMouseMoved = onMouseMoved
    }

    func start() {
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            MainActor.assumeIsolated { self?.onMouseMoved() }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            MainActor.assumeIsolated { self?.onMouseMoved() }
            return event
        }
    }

    func stop() {
        cancelAll()
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor); self.mouseMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
    }

    func cancelEdgeReveal() { edgeWork?.cancel(); edgeWork = nil }
    func cancelHide() { hideWork?.cancel(); hideWork = nil }

    func cancelAll() {
        cancelEdgeReveal()
        cancelHide()
    }

    func markHidden() {
        cancelAll()
        lastEdge = Date()
    }

    func evaluate(
        sessionActive: Bool,
        focusActive: Bool,
        lineEnabled: Bool,
        edgeReveal: Bool,
        pinned: Bool,
        isDragging: Bool,
        lineVisible: Bool,
        lineFrame: NSRect,
        showLine: @escaping () -> Void,
        hideLine: @escaping () -> Void
    ) {
        guard sessionActive, !focusActive else { cancelEdgeReveal(); return }
        let point = NSEvent.mouseLocation

        if lineEnabled && edgeReveal && !lineVisible,
           isAtRevealEdge(point), Date().timeIntervalSince(lastEdge) > 1.5 {
            if edgeWork == nil {
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    edgeWork = nil
                    guard self.isAtRevealEdge(NSEvent.mouseLocation) else { return }
                    self.lastEdge = Date()
                    showLine()
                }
                edgeWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
            }
        } else {
            cancelEdgeReveal()
        }

        if lineVisible && !pinned {
            if menuTracking || isDragging || lineFrame.insetBy(dx: -10, dy: -15).contains(point) {
                cancelHide()
            } else if hideWork == nil {
                let work = DispatchWorkItem { hideLine() }
                hideWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
            }
        }
    }

    private func isAtRevealEdge(_ point: NSPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) else { return false }
        return point.y >= screen.frame.maxY - 2 && abs(point.x - screen.frame.midX) < 180
    }
}
