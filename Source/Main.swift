import AppKit
import SwiftUI

@MainActor final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    let reader = Reader()
    let shortcut = Shortcut()
    var item: NSStatusItem!
    var window: NSWindow!
    var capturing = false
    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName:"waveform.circle",accessibilityDescription:"Readback")
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        let host = NSHostingController(rootView:ReadingRoom(reader:reader))
        window = NSWindow(contentViewController:host); window.title = "Readback"
        window.styleMask = [.titled,.closable,.resizable,.miniaturizable]
        window.setContentSize(NSSize(width:670,height:505)); window.center(); window.isReleasedWhenClosed = false
        // Give the text editors the standard macOS editing shortcuts.
        let main = NSMenu(), editItem = NSMenuItem(), edit = NSMenu(title:"Edit")
        for (name,sel,key) in [("Undo","undo:","z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(sel),keyEquivalent:key)
        }
        editItem.submenu = edit; main.addItem(editItem); NSApp.mainMenu = main
        shortcut.action = { [weak self] in self?.hotKey() }
        if !shortcut.install() { reader.error = "⌥⇧R is in use. Paste text here or use Services → Read with Readback." }
        reader.onError = { [weak self] in self?.show() }
        NSApp.servicesProvider = self
        show()
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        let status = menu.addItem(withTitle:reader.status,action:nil,keyEquivalent:""); status.isEnabled = false
        add(menu,"Open Readback",#selector(show))
        if reader.playing { add(menu,reader.paused ? "Resume" : "Pause",#selector(pause)); add(menu,"Replay passage",#selector(replay)) }
        if reader.busy { add(menu,"Stop reading",#selector(stop)) }
        menu.addItem(.separator()); add(menu,"Quit Readback",#selector(quit))
    }
    func add(_ menu:NSMenu,_ name:String,_ action:Selector) { menu.addItem(withTitle:name,action:action,keyEquivalent:"").target = self }
    @objc func pause() { reader.togglePause() }
    @objc func stop() { reader.stop() }
    @objc func replay() { reader.replay() }
    @objc func quit() { reader.stop(); NSApp.terminate(nil) }
    @objc func show() { window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true) }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool { show(); return true }
    func hotKey() {
        if reader.busy { reader.stop(); return }
        guard !capturing else { return }; capturing = true
        Task {
            defer { capturing = false }
            do { let selected = try await shortcut.capture(); reader.source = selected; reader.start() }
            catch { reader.error = error.localizedDescription; show() }
        }
    }
    @objc func readSelection(_ pasteboard:NSPasteboard,userData:String?,error:AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let value = pasteboard.string(forType:.string), !value.isEmpty else { error.pointee = "Select text first."; return }
        reader.source = value; reader.start()
    }
}
@main struct Readback {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = Delegate(); app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
