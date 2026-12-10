import AppKit
import SwiftUI
import AVFoundation

@MainActor final class Reader: ObservableObject {
    let engine: Engine
    @Published var source = ""
    @Published var prepared = ""
    @Published var status = "Ready"
    @Published var busy = false
    @Published var playing = false
    @Published var paused = false
    @Published var error = ""
    @Published var part = ""
    @Published var profileID: UUID { didSet { persist() } }
    @Published var voiceID: UUID { didSet { persist() } }
    @Published var profiles: [Profile] { didSet { persist() } }
    @Published var voices: [VoicePreset] { didSet { persist() } }
    @Published var model: String { didSet { engine.defaults.set(model,forKey:"model") } }
    @Published var cap: Double { didSet { engine.defaults.set(cap,forKey:"limit") } }
    @Published var catalog: [Voice] = []
    @Published var catalogStatus = ""
    var onError: (() -> Void)?
    private var job: Task<Void,Never>?
    private let output: PassageOutput
    private var activeFeed: SpeechFeed?
    @Published var latency = ""
    @Published var sampleID: String?
    @Published var sampleError = ""
    private var samplePlayer: AVAudioPlayer?
    private var sampleJob: Task<Void,Never>?
    private var loadingCatalog = false
    private var token = UUID()
    var currentProfile: Profile { profiles.first { $0.id == profileID } ?? profiles[0] }
    var currentVoice: VoicePreset { voices.first { $0.id == voiceID } ?? voices[0] }
    init(engine: Engine? = nil, output: PassageOutput? = nil) {
        self.output = output ?? SpeechOutput()
        self.engine = engine ?? Engine()
        let d = self.engine.defaults
        func read<T:Decodable>(_ key:String, _ fallback:T) -> T {
            guard let data = d.data(forKey:key), let value = try? JSONDecoder().decode(T.self,from:data) else { return fallback }
            return value
        }
        var ps = read("profiles",Profile.starter)
        if ps.isEmpty { ps = Profile.starter }
        var vs = read("voices",[VoicePreset(name:"Aanya", voice:"sv_enhdbrj5",speed:1.0),VoicePreset(name:"Aarav",voice:"sv_r22w7pwe",speed:1.0)])
        if vs.isEmpty { vs = [VoicePreset(name:"Aanya", voice:"sv_enhdbrj5",speed:1)] }
        profiles = ps; voices = vs
        profileID = UUID(uuidString:d.string(forKey:"profileID") ?? "") ?? ps[0].id
        voiceID = UUID(uuidString:d.string(forKey:"voiceID") ?? "") ?? vs[0].id
        if !d.bool(forKey:"migratedModel02") {
            d.set("gemini-3.1-flash-lite", forKey:"model")
            d.set(true,forKey:"migratedModel02")
        }
        model = d.string(forKey:"model") ?? "gemini-3.1-flash-lite"
        catalog = read("voiceCatalog02", [Voice]())
        cap = d.object(forKey:"limit") == nil ? 0.05 : d.double(forKey:"limit")
    }
    private func persist() {
        let d = self.engine.defaults
        d.set(try? JSONEncoder().encode(profiles),forKey:"profiles")
        d.set(try? JSONEncoder().encode(voices),forKey:"voices")
        d.set(profileID.uuidString,forKey:"profileID"); d.set(voiceID.uuidString,forKey:"voiceID")
    }
    func loadCatalog(force: Bool = false) async {
        let last = engine.defaults.double(forKey:"voiceCatalogDate")
        if loadingCatalog || (!force && !catalog.isEmpty && Date().timeIntervalSince1970-last < 86400) { return }
        loadingCatalog = true; defer { loadingCatalog = false }
        catalogStatus = "Loading voices…"
        do {
            catalog = try await engine.voices()
            engine.defaults.set(try JSONEncoder().encode(catalog),forKey:"voiceCatalog02")
            engine.defaults.set(Date().timeIntervalSince1970,forKey:"voiceCatalogDate")
            catalogStatus = ""
        } catch {
            catalogStatus = catalog.isEmpty ? "Couldn’t load the voice catalog. Check your connection and retry." : "Showing the last downloaded catalog."
        }
    }
    func choose(_ voice: Voice) {
        if let existing = voices.first(where:{ $0.voice == voice.id }) { voiceID = existing.id; return }
        let p = VoicePreset(name:voice.name,voice:voice.id,speed:currentVoice.speed)
        voices.append(p); voiceID = p.id
    }
    func stopSample() {
        sampleJob?.cancel(); sampleJob = nil; samplePlayer?.stop(); samplePlayer = nil; sampleID = nil
    }
    func audition(_ voice: Voice) {
        let same = sampleID == voice.id
        stopSample(); sampleError = ""
        guard !same, !busy else { return }
        sampleID = voice.id
        sampleJob = Task {
            do {
                let data = try await engine.sample(voice)
                try Task.checkCancellation()
                let player = try AVAudioPlayer(data:data)
                guard player.play() else { throw Issue("Couldn’t play this sample.") }
                samplePlayer = player
                while player.isPlaying { try await Task.sleep(nanoseconds:80_000_000) }
            } catch {
                guard !Task.isCancelled else { return }
                sampleError = error.localizedDescription
            }
            if !Task.isCancelled { samplePlayer = nil; sampleID = nil }
        }
    }
    func stop() {
        token = UUID(); job?.cancel(); job = nil
        activeFeed?.cancel(); activeFeed = nil; output.stop()
        busy = false; playing = false; paused = false; status = "Ready"; part = ""
    }
    func togglePause() {
        guard playing else { return }
        output.togglePause(); paused = output.paused; status = paused ? "Paused" : "Reading"
    }
    func replay() {
        guard playing else { return }
        output.replay(); paused = false; status = "Reading"
    }
    private func finishPassage() async throws {
        while !output.drained { try await Task.sleep(nanoseconds:15_000_000) }
        try Task.checkCancellation()
        playing = false; paused = false
    }
    func start(preview: Bool = false) {
        stopSample(); stop(); error = ""; prepared = ""; latency = ""
        let input = source.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !input.isEmpty else { status = "Select or paste a passage first."; return }
        let id = token, profile = currentProfile, voice = currentVoice, chosenModel = model, limit = cap
        let prose = profile.filtersPDF ? PDFMath.removingEquations(from:input) : input
        let blocks = Chunks.split(prose,limit:3600)
        guard !blocks.isEmpty else { status = "Everything in this passage was skipped."; return }
        busy = true
        let began = ProcessInfo.processInfo.systemUptime
        job = Task {
            do {
                if !preview { try output.prepare() }
                var start = 0
                var audible = false
                while start < blocks.count {
                    try Task.checkCancellation()
                    var end = start, bytes = 0
                    while end < blocks.count && end - start < 20 {
                        let size = blocks[end].utf8.count
                        if end > start && (bytes + size > 5400 || (start == 0 && !preview)) { break }
                        bytes += size; end += 1
                    }
                    if !playing { status = profile.ai ? "Preparing with Gemini…" : "Preparing passage…" }
                    let cleaned = try await engine.clean(Array(blocks[start..<end]), profile:profile,model:chosenModel,cap:limit)
                    try Task.checkCancellation()
                    let spoken = cleaned.filter { !$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }.joined(separator:"\n\n")
                    if !spoken.isEmpty {
                        audible = true
                        prepared += (prepared.isEmpty ? "" : "\n\n") + spoken
                    }
                    if !preview {
                        for passage in Chunks.split(spoken,limit:1600) {
                            try Task.checkCancellation()
                            // Start at most one speech request ahead while the previous sound drains.
                            let requested = ProcessInfo.processInfo.systemUptime
                            let feed = try engine.speech(passage,preset:voice)
                            activeFeed = feed
                            try await finishPassage()
                            output.begin(); part = passage; status = "Generating voice…"
                            for try await packet in feed.chunks {
                                try Task.checkCancellation()
                                try output.append(packet)
                                if !playing {
                                    playing = true; status = "Reading"
                                    if latency.isEmpty {
                                        let now = ProcessInfo.processInfo.systemUptime
                                        latency = String(format:"First audio queued in %.1fs · preparation %.1fs · voice %.1fs", now-began, requested-began, now-requested)
                                    }
                                }
                            }
                            try Task.checkCancellation()
                            activeFeed = nil
                        }
                    }
                    start = end
                }
                if !preview { try await finishPassage() }
                status = !audible ? "Everything in this passage was skipped." : (preview ? "Preview ready" : "Finished reading")
            } catch {
                guard token == id else { return }
                activeFeed?.cancel(); activeFeed = nil
                if playing { try? await finishPassage() }
                guard token == id else { return }
                output.stop()
                self.error = error.localizedDescription
                status = "Reading interrupted"; onError?()
            }
            if token == id { busy = false; playing = false; output.stop(); part = ""; paused = false }
        }
    }
}
