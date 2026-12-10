import SwiftUI
struct KeySetup: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Text("API Keys").font(.system(size:25,weight:.semibold,design:.serif))
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Text("Use your own accounts. Readback saves the keys in this Mac’s Keychain.")
            ForEach(Provider.allCases) { provider in
                KeyRow(provider:provider)
            }
        }.padding(24).frame(width:500)
    }
}
private struct KeyRow: View {
    let provider: Provider
    @State private var entry = ""
    @State private var message = ""
    @State private var failed = false
    @State private var hasSaved = false
    var body: some View {
        GroupBox {
            VStack(alignment:.leading,spacing:8) {
                HStack {
                    Text(provider.purpose).font(.callout)
                    Spacer()
                    Link("Get key ↗",destination:provider.url)
                }
                HStack {
                    SecureField(hasSaved ? "Paste a replacement key" : "Paste your key here",text:$entry)
                        .textFieldStyle(.roundedBorder)
                    Button("Save") {
                        do {
                            try Keys.store.save(entry,for:provider)
                            entry = ""; failed = false; hasSaved = true; message = "Saved to Keychain."
                        } catch { failed = true; message = error.localizedDescription }
                    }.disabled(entry.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
                if !message.isEmpty { Text(message).font(.caption).foregroundColor(failed ? .red : .secondary) }
            }.padding(5)
        } label: { Text(provider.rawValue).font(.headline) }
        .onAppear {
            do {
                hasSaved = try Keys.store.contains(provider)
                if hasSaved { message = "Saved to Keychain." }
            } catch { failed = true; message = error.localizedDescription }
        }
    }
}
