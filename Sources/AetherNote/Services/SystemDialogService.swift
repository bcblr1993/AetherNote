import AppKit
import UniformTypeIdentifiers
import AetherNoteCore

/// Decouples AppKit panels, pasteboard, and alerts from AppModel state logic.
@MainActor
protocol SystemDialogServing {
    func copyToPasteboard(_ text: String)
    func openDirectory(_ url: URL)
    func saveFile(defaultName: String, contentType: UTType, write: (URL) throws -> Void) -> Result<Bool, Error>
    func chooseJSONFile() -> URL?
    func chooseImageFiles() -> [URL]
    func confirmRestore(nonEmptyDays: Int, entryCountText: String, title: String, warning: String, confirmTitle: String, cancelTitle: String) -> Bool
}

@MainActor
struct SystemDialogService: SystemDialogServing {
    func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func openDirectory(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    func saveFile(defaultName: String, contentType: UTType, write: (URL) throws -> Void) -> Result<Bool, Error> {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [contentType]
        panel.nameFieldStringValue = defaultName
        guard panel.runModal() == .OK, let url = panel.url else { return .success(false) }
        do {
            try write(url)
            return .success(true)
        } catch {
            return .failure(error)
        }
    }

    func chooseJSONFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    func chooseImageFiles() -> [URL] {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .png, .jpeg, .heic, .webP]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }

    func confirmRestore(
        nonEmptyDays: Int,
        entryCountText: String,
        title: String,
        warning: String,
        confirmTitle: String,
        cancelTitle: String
    ) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = "\(warning)\n\n\(nonEmptyDays) · \(entryCountText)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: confirmTitle)
        alert.addButton(withTitle: cancelTitle)
        return alert.runModal() == .alertFirstButtonReturn
    }
}
