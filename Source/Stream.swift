import Foundation
import AVFoundation
import AudioToolbox
import CoreAudio

typealias AudioChunks = AsyncThrowingStream<Data, Error>

struct SpeechFeed {
    let chunks: AudioChunks
    let cancel: () -> Void
}

// Keep one connection pool; URLSession delivers response data in network-sized packets.
final class SpeechTransport: NSObject, URLSessionDataDelegate {
    let config: URLSessionConfiguration
    private lazy var session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    private let lock = NSLock()
    private var receivers = [Int:AudioChunks.Continuation]()
    init(_ config: URLSessionConfiguration) { self.config = config }
    func open(_ request: URLRequest) -> SpeechFeed {
        let task = session.dataTask(with: request)
        let stream = AudioChunks { continuation in
            lock.lock()
            receivers[task.taskIdentifier] = continuation
            lock.unlock()
            continuation.onTermination = { @Sendable reason in
                if case .cancelled = reason { task.cancel() }
            }
        }
        task.resume()
        return SpeechFeed(chunks:stream, cancel:{ task.cancel() })
    }
    private func receiver(_ task: URLSessionTask, remove: Bool = false) -> AudioChunks.Continuation? {
        lock.lock(); defer { lock.unlock() }
        return remove ? receivers.removeValue(forKey:task.taskIdentifier) : receivers[task.taskIdentifier]
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition)->Void) {
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            receiver(dataTask,remove:true)?.finish(throwing: HTTPFailure(service:"Kenpath",status:(response as? HTTPURLResponse)?.statusCode ?? 0))
            completionHandler(.cancel); return
        }
        completionHandler(.allow)
    }
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        receiver(dataTask)?.yield(data)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        receiver(task,remove:true)?.finish(throwing:error)
    }
}

@MainActor protocol PassageOutput: AnyObject {
    var paused: Bool { get }
    var drained: Bool { get }
    func prepare() throws
    func begin()
    func append(_ data: Data) throws
    func togglePause()
    func replay()
    func stop()
}
@MainActor final class SpeechOutput: PassageOutput {
    private var engine: AVAudioEngine?
    private var node: AVAudioPlayerNode?
    private let format = AVAudioFormat(standardFormatWithSampleRate:24000, channels:1)!
    private var buffers = [AVAudioPCMBuffer]()
    private var pending = 0
    private var generation = 0
    private(set) var paused = false
    var drained: Bool { pending == 0 && !paused }
    var hasAudio: Bool { !buffers.isEmpty }
    func prepare() throws {
        if let engine = engine {
            if !engine.isRunning { try engine.start() }
            return
        }
        var address = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDefaultOutputDevice, mScope:kAudioObjectPropertyScopeGlobal, mElement:kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var component = AudioComponentDescription(componentType:kAudioUnitType_Output, componentSubType:kAudioUnitSubType_HALOutput, componentManufacturer:kAudioUnitManufacturer_Apple,componentFlags:0,componentFlagsMask:0)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&address,0,nil,&size,&device) == noErr,
              device != kAudioObjectUnknown, AudioComponentFindNext(nil,&component) != nil else {
            throw Issue("Choose a sound output in System Settings, then try reading again.")
        }
        let engine = AVAudioEngine(), node = AVAudioPlayerNode()
        engine.attach(node); engine.connect(node,to:engine.mainMixerNode,format:format)
        try engine.start()
        self.engine = engine; self.node = node
    }
    func begin() { reset(); buffers.removeAll(keepingCapacity:true) }
    func append(_ data: Data) throws {
        guard data.count >= 2, data.count.isMultiple(of:2) else { throw Issue("Incomplete PCM samples from Kenpath.") }
        let samples = data.count / 2
        guard let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(samples)), let floats = buffer.floatChannelData?[0] else { throw Issue("Couldn’t allocate the playback buffer.") }
        buffer.frameLength = buffer.frameCapacity
        data.withUnsafeBytes { raw in
            for i in 0..<samples {
                let value = UInt16(raw[2*i]) | (UInt16(raw[2*i+1]) << 8)
                floats[i] = Float(Int16(bitPattern:value)) / 32768
            }
        }
        guard let node = node else { throw Issue("Audio playback could not start.") }
        buffers.append(buffer); schedule(buffer)
        if !paused && !node.isPlaying { node.play() }
    }
    private func schedule(_ buffer: AVAudioPCMBuffer) {
        let ticket = generation
        pending += 1
        node?.scheduleBuffer(buffer, completionCallbackType:.dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.generation == ticket else { return }
                self.pending -= 1
            }
        }
    }
    func togglePause() {
        if paused { node?.play() } else { node?.pause() }
        paused.toggle()
    }
    func replay() {
        guard hasAudio else { return }
        reset()
        for buffer in buffers { schedule(buffer) }
        node?.play()
    }
    private func reset() { generation += 1; node?.stop(); paused = false; pending = 0 }
    func stop() { begin(); engine?.stop() }
}
