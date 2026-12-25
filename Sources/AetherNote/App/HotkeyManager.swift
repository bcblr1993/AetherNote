import Carbon

/// Registers and releases AetherNote's global Carbon hotkeys.
@MainActor
final class HotkeyManager {
    enum Shortcut: UInt32 {
        case popover = 1
        case clothesline = 2
        case notebook = 3
    }

    private var hotKeys: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private let onTrigger: (Shortcut) -> Void

    init(onTrigger: @escaping (Shortcut) -> Void) {
        self.onTrigger = onTrigger
    }

    func register() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &id
            )
            let manager = Unmanaged<HotkeyManager>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                if let shortcut = Shortcut(rawValue: id.id) {
                    manager.onTrigger(shortcut)
                }
            }
            return noErr
        }, 1, &spec, pointer, &handler)

        let bindings: [(Shortcut, UInt32)] = [
            (.popover, UInt32(kVK_ANSI_N)),
            (.clothesline, UInt32(kVK_ANSI_L)),
            (.notebook, UInt32(kVK_ANSI_J))
        ]
        for (shortcut, key) in bindings {
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                key,
                UInt32(controlKey | optionKey),
                EventHotKeyID(signature: 0x41454E54, id: shortcut.rawValue),
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref { hotKeys.append(ref) }
        }
    }

    func unregister() {
        hotKeys.forEach { UnregisterEventHotKey($0) }
        hotKeys.removeAll()
        if let handler {
            RemoveEventHandler(handler)
            self.handler = nil
        }
    }
}
