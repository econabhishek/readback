import SwiftUI
import AppKit

private let ink = Color(red:0.14,green:0.17,blue:0.16)
private let pine = Color(red:0.03,green:0.36,blue:0.30)
private let paper = Color(red:0.977,green:0.972,blue:0.947)
struct ReadingRoom: View {
    @ObservedObject var reader: Reader
    @State private var browse = false
    @State private var settings = false
    @State private var connections = false
    @State private var tab = 0
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Image(systemName:"waveform.circle.fill").font(.system(size:34)).foregroundColor(pine)
                Text("Readback").font(.system(size:33,weight:.semibold,design:.serif))
                Spacer()
                Button("API Keys") { connections = true }
                Button { settings = true } label: { Label("Presets",systemImage:"slider.horizontal.3") }
            }
            HStack {
                Picker("Cleanup",selection:$reader.profileID) { ForEach(reader.profiles) { Text($0.name).tag($0.id) } }
                Picker("Voice",selection:$reader.voiceID) { ForEach(reader.voices) { Text($0.name).tag($0.id) } }
                Button("Browse voices…") { browse = true }
            }.disabled(reader.busy)
            HStack {
                Picker("Text",selection:$tab) { Text("Original").tag(0); Text("Spoken text").tag(1) }
                    .pickerStyle(.segmented).labelsHidden().frame(width:215)
                Spacer()
                Toggle("Filter PDF equations",isOn:Binding(get:{ reader.currentProfile.filtersPDF },set:{ enabled in
                    if let i = reader.profiles.firstIndex(where: { $0.id == reader.currentProfile.id }) {
                        reader.profiles[i].pdfFilter = enabled; reader.prepared = ""
                    }
                })).disabled(reader.busy).help("Remove recognizable formulas before applying this preset.")
                Text("\(reader.source.split(whereSeparator: { $0.isWhitespace }).count) words").foregroundColor(.secondary)
            }
            Group {
                if tab == 0 {
                    ZStack(alignment:.topLeading) {
                        TextEditor(text:$reader.source).scrollContentBackground(.hidden).disabled(reader.busy)
                        if reader.source.isEmpty { Text("Paste a passage, or select text in another app and press ⌥⇧R.").foregroundColor(.secondary).padding(.horizontal,5).allowsHitTesting(false) }
                    }
                } else {
                    ScrollView { Text(reader.prepared.isEmpty ? "Preview the passage to see what will be spoken." : reader.prepared).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
                }
            }.font(.system(size:18,design:.serif)).padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
             .background(.white.opacity(0.7)).overlay(RoundedRectangle(cornerRadius:9).stroke(.black.opacity(0.1))).cornerRadius(9)
            if !reader.latency.isEmpty { Text(reader.latency).font(.caption).foregroundColor(.secondary) }
            if !reader.error.isEmpty {
                Text(reader.error).font(.callout).foregroundColor(Color(red:0.58,green:0.19,blue:0.12)).textSelection(.enabled)
            }
            HStack {
                if reader.busy { ProgressView().controlSize(.small) }
                Text(reader.status).font(.callout).foregroundColor(.secondary)
                Spacer()
                if reader.busy {
                    if reader.playing {
                        Button { reader.replay() } label: { Image(systemName:"gobackward") }.help("Replay this passage")
                        Button(reader.paused ? "Resume" : "Pause") { reader.togglePause() }
                    }
                    Button("Stop") { reader.stop() }.keyboardShortcut(.escape,modifiers:[])
                } else {
                    Button("Preview") { tab = 1; reader.start(preview:true) }.disabled(reader.source.isEmpty)
                    Button { reader.start() } label: { Label("Read aloud",systemImage:"play.fill") }.buttonStyle(.borderedProminent).tint(pine).disabled(reader.source.isEmpty)
                }
            }
        }.padding(24).frame(minWidth:570,minHeight:440).foregroundColor(ink).background(paper).preferredColorScheme(.light)
        .task { await reader.loadCatalog() }
        .sheet(isPresented:$connections) { KeySetup() }
        .sheet(isPresented:$browse) { VoiceBrowser(reader:reader) }
        .sheet(isPresented:$settings) { Presets(reader:reader) }
        .onChange(of:reader.source) { _ in if !reader.busy { reader.prepared = ""; reader.error = ""; reader.status = "Ready" } }
        .onChange(of:reader.profileID) { _ in reader.prepared = "" }
    }
}
struct Presets: View {
    @ObservedObject var reader: Reader
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var rule = ""
    @State private var voiceTitle = ""
    @State private var voiceCode = ""
    @State private var pace = 1.0
    @AppStorage("speech.limit") private var speechLimit = 20000
    @State private var section = 0
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack { Text("Presets").font(.system(size:27,weight:.semibold,design:.serif)); Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.defaultAction) }
            Picker("",selection:$section) { Text("Cleanup").tag(0); Text("Voice").tag(1); Text("Usage").tag(2) }.pickerStyle(.segmented)
            if section == 0 {
                Picker("Preset",selection:$reader.profileID) { ForEach(reader.profiles) { Text($0.name).tag($0.id) } }
                TextField("Preset name",text:$title)
                Text("Reading instructions").font(.headline)
                TextEditor(text:$rule).font(.body).frame(height:90).border(.gray.opacity(0.3))
                HStack {
                    Button("Save changes") {
                        if let i = reader.profiles.firstIndex(where:{$0.id == reader.profileID}) {
                            reader.profiles[i].name = title; reader.profiles[i].instruction = rule; reader.prepared = ""
                        }
                    }.disabled(!reader.currentProfile.ai || invalid)
                    Button("Save as new preset") {
                        let p = Profile(name:title,instruction:rule,ai:true,pdfFilter:reader.currentProfile.filtersPDF); reader.profiles.append(p); reader.profileID = p.id
                    }.disabled(invalid)
                }
                Text("Custom instructions send the selected text to Gemini. As written, Plain Markdown and Skip LaTeX extras run locally.").font(.caption).foregroundColor(.secondary)
            } else if section == 1 {
                Picker("Preset",selection:$reader.voiceID) { ForEach(reader.voices) { Text($0.name).tag($0.id) } }
                TextField("Preset name",text:$voiceTitle)
                HStack {
                    if !reader.catalog.isEmpty {
                        Picker("Voice",selection:$voiceCode) {
                            if !reader.catalog.contains(where:{$0.id == voiceCode}) { Text(voiceCode).tag(voiceCode) }
                            ForEach(reader.catalog) { Text($0.name + " · " + $0.language).tag($0.id) }
                        }
                    }
                    Button("Load Kenpath voices") { Task { await reader.loadCatalog(force:true) } }
                }
                if !reader.catalogStatus.isEmpty { Text(reader.catalogStatus).font(.caption) }
                TextField("Kenpath voice ID",text:$voiceCode)
                HStack { Text("Speed"); Slider(value:$pace,in:0.7...1.5,step:0.05); Text(String(format:"%.2f×",pace)).monospacedDigit() }
                HStack {
                    Button("Save changes") {
                        if let i = reader.voices.firstIndex(where:{$0.id == reader.voiceID}) { reader.voices[i] = VoicePreset(id:reader.voiceID,name:voiceTitle,voice:voiceCode,speed:pace) }
                    }
                    Button("Save as new preset") {
                        let v = VoicePreset(name:voiceTitle,voice:voiceCode,speed:pace); reader.voices.append(v); reader.voiceID = v.id
                    }
                }.disabled(voiceTitle.trimmingCharacters(in:.whitespaces).isEmpty || !voiceCode.hasPrefix("sv_"))
            } else {
                Picker("Gemini model",selection:$reader.model) {
                    Text("3.1 Flash-Lite · recommended").tag("gemini-3.1-flash-lite")
                    Text("2.5 Flash-Lite · legacy access").tag("gemini-2.5-flash-lite")
                }
                Stepper("Daily cleanup budget   " + String(format:"$%.2f",reader.cap),value:$reader.cap,in:0...1,step:0.01)
                Text("Estimated Gemini usage today   " + String(format:"$%.5f",reader.engine.usage(reader.engine.day))).monospacedDigit()
                Stepper("Daily speech limit   " + String(speechLimit) + " characters",value:$speechLimit,in:0...200000,step:5000)
                Text("Kenpath characters requested today   " + String(reader.engine.defaults.integer(forKey:"speech.chars." + reader.engine.day))).monospacedDigit()
                Text("The app reserves an estimate before each Gemini request. Failed or interrupted requests can retain that estimate. Kenpath speech is billed separately. Replay and unchanged passages reuse a session cache.").font(.callout).foregroundColor(.secondary)
            }
            Spacer()
        }.padding(24).frame(width:510,height:410).background(paper)
        .onAppear { readProfile(); readVoice() }
        .onChange(of:reader.profileID) { _ in readProfile() }.onChange(of:reader.voiceID) { _ in readVoice() }
    }
    var invalid: Bool { title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || rule.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    func readProfile() { title = reader.currentProfile.name; rule = reader.currentProfile.instruction }
    func readVoice() { voiceTitle = reader.currentVoice.name; voiceCode = reader.currentVoice.voice; pace = reader.currentVoice.speed }
}

struct VoiceBrowser: View {
    @ObservedObject var reader: Reader
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    private var results: [Voice] {
        let words = query.split(whereSeparator: { $0.isWhitespace })
        return reader.catalog.filter { voice in
            let description = voice.name + " " + voice.detail
            return words.allSatisfy { description.localizedCaseInsensitiveContains(String($0)) }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Voice library").font(.system(size:27,weight:.semibold,design:.serif))
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            TextField("Search by name, language or accent",text:$query)
                .textFieldStyle(.roundedBorder)
            HStack {
                Text(reader.catalogStatus.isEmpty ? "\(results.count) voices" : reader.catalogStatus)
                    .font(.caption).foregroundColor(.secondary)
                Spacer()
                Button("Refresh") { Task { await reader.loadCatalog(force:true) } }
            }
            if !reader.sampleError.isEmpty { Text(reader.sampleError).font(.caption).foregroundColor(.red) }
            if !reader.catalog.isEmpty && results.isEmpty { Text("No matching voices.").foregroundColor(.secondary) }
            List(results) { voice in
                HStack {
                    Button { reader.audition(voice) } label: {
                        Image(systemName:reader.sampleID == voice.id ? "stop.circle.fill" : "play.circle")
                            .font(.title2).foregroundColor(pine)
                    }.buttonStyle(.borderless).accessibilityLabel("Sample " + voice.name)
                    VStack(alignment:.leading) {
                        Text(voice.name).fontWeight(.medium)
                        if !voice.detail.isEmpty { Text(voice.detail).font(.caption).foregroundColor(.secondary) }
                    }
                    Spacer()
                    Button(reader.currentVoice.voice == voice.id ? "Selected" : "Use voice") {
                        reader.choose(voice); dismiss()
                    }.disabled(reader.currentVoice.voice == voice.id)
                }.padding(.vertical,3)
            }
        }.padding(20).frame(width:510,height:440).background(paper)
        .task { await reader.loadCatalog() }.onDisappear { reader.stopSample() }
    }
}
