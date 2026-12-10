import AppKit
import Carbon
import SwiftUI

private func selectionAttribute(_ element: AXUIElement, _ name: CFString) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name, &value) == .success ? value : nil
}
@MainActor final class Shortcut {
    var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var action: (() -> Void)?
    func install() -> Bool {
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _,event,ptr in
            guard let ptr = ptr, let event = event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr, id.signature == 0x5244424B else { return OSStatus(eventNotHandledErr) }
            let target = Unmanaged<Shortcut>.fromOpaque(ptr).takeUnretainedValue()
            Task { @MainActor in target.action?() }
            return noErr
        },1,&kind,Unmanaged.passUnretained(self).toOpaque(),&handler)
        guard result == noErr else { return false }
        return RegisterEventHotKey(UInt32(kVK_ANSI_R),UInt32(optionKey | shiftKey),EventHotKeyID(signature:0x5244424B,id:1),GetApplicationEventTarget(),0,&ref) == noErr
    }
    func capture() async throws -> String {
        guard AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary) else { throw Issue("Allow Readback in System Settings → Privacy & Security → Accessibility, then select text and press ⌥⇧R again. Pasting into Readback also works.") }
        let system = AXUIElementCreateSystemWide()
        if let item = selectionAttribute(system,kAXFocusedUIElementAttribute as CFString), CFGetTypeID(item) == AXUIElementGetTypeID() {
            let field = item as! AXUIElement
            if selectionAttribute(field,kAXSubroleAttribute as CFString) as? String == "AXSecureTextField" { throw Issue("Select text outside a password field.") }
            if let text = selectionAttribute(field,kAXSelectedTextAttribute as CFString) as? String, !text.isEmpty { return text }
        }
        // Some browser editors expose the selection only through Copy. Read only a fresh clipboard change.
        let board = NSPasteboard.general
        let original = (board.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType:type).map { (type,$0) } }
        }
        let count = board.changeCount
        guard let front = NSWorkspace.shared.frontmostApplication,
              let down = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(kVK_ANSI_C),keyDown:true),
              let up = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(kVK_ANSI_C),keyDown:false) else { throw Issue("Couldn’t capture this selection. Paste it into Readback.") }
        down.flags = .maskCommand; up.flags = .maskCommand
        down.postToPid(front.processIdentifier); up.postToPid(front.processIdentifier)
        for _ in 0..<20 {
            try await Task.sleep(nanoseconds:25_000_000)
            if board.changeCount != count {
                let text = board.string(forType:.string) ?? ""
                let items = original.map { pairs -> NSPasteboardItem in
                    let item = NSPasteboardItem()
                    for (type,data) in pairs { item.setData(data,forType:type) }; return item
                }
                board.clearContents(); if !items.isEmpty { board.writeObjects(items) }
                if !text.isEmpty { return text }; break
            }
        }
        throw Issue("No selected text was available. Highlight a passage or paste it into Readback.")
    }
}
