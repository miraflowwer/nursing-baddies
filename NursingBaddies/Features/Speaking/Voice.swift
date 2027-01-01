import AVFoundation
import Accelerate
import Speech

// The Mac's own recognizer. It works on this Mac alone, and the sound is never written anywhere: it goes through memory and is gone.
final class MacEars: NSObject, Ears, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    private static let english = Locale(identifier: "en_US")
    let sound = Sound()
    // The microphone hands its sound over on a queue that does nothing else, so none of it is dropped. It is opened and closed on another.
    private let line = DispatchQueue(label: "ears", qos: .userInitiated), hand = DispatchQueue(label: "ears.microphone", qos: .userInitiated)
    private var capture: AVCaptureSession?, watch: [NSObjectProtocol] = [], opened = Date.distantPast, waiting: [Float] = [], waitingHead = 0, pcmScratch: [Float] = [], scaleScratch: [Float] = [], told: (Heard) -> Void = { _ in }, lost: () -> Void = {}
    // Two of them listen side by side: the quick one for what she sees while she speaks, the exact one a sentence later for what is kept.
    // Each has its own analyzer. In a shared one they also share their answers, and either all are quick or all are late.
    private var analyzers: [SpeechAnalyzer] = [], feeds: [AsyncStream<AnalyzerInput>.Continuation] = [], listeners: [Task<Void, Never>] = [], form: AVAudioFormat?
    struct Timed { var word: Word, start: Double, end: Double }
    private let lock = NSLock(); private var quick: [Timed] = [], exact: [Timed] = [], open: [Word] = [], heard = Heard(), telling = false
    private var quickSorted = true, exactSorted = true, lastQuickStart = -Double.infinity, lastExactEnd = -Double.infinity
    // Screen runs play a recording instead, so they never listen to the room
    private let recording: URL?; private var playing: Task<Void, Never>?
    init(recording: URL? = nil) { self.recording = recording }
    deinit { stop() }

    func open(fetching: @escaping (Double) -> Void, told: @escaping (Heard) -> Void, lost: @escaping () -> Void) async throws {
        self.told = told; self.lost = lost; sound.clear()
        lock.withLock { quick = []; exact = []; open = []; heard = Heard(); quickSorted = true; exactSorted = true; lastQuickStart = -Double.infinity; lastExactEnd = -Double.infinity }
        line.sync { waiting.removeAll(keepingCapacity: true); waitingHead = 0 }
        if recording == nil { guard await MacEars.allowed() else { throw Deaf.refused } }
        try await prepare(fetching)
        do { if let recording { try await play(recording) } else { try await onHand { try self.listen() } } } catch { await free(); throw error }
    }
    func close() async -> Heard {
        playing?.cancel(); playing = nil; try? await onHand { self.stop() }
        line.sync { if waitingHead < waiting.count { hear(Array(waiting[waitingHead...])); waiting.removeAll(keepingCapacity: false); waitingHead = 0 } }
        feeds.forEach { $0.finish() }; for a in analyzers { try? await a.finalizeAndFinishThroughEndOfInput() }; for l in listeners { await l.value }
        await free(); return lock.withLock { heard }
    }
    private func onHand(_ body: @escaping () throws -> Void) async throws { try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in hand.async { c.resume(with: Result(catching: body)) } } }

    // MARK: The recognizer

    private func prepare(_ fetching: @escaping (Double) -> Void) async throws {
        guard SpeechTranscriber.isAvailable else { throw Deaf.broken("This Mac has no recognizer of its own.") }
        let marks: Set<SpeechTranscriber.ResultAttributeOption> = [.transcriptionConfidence, .audioTimeRange]
        let fast = SpeechTranscriber(locale: MacEars.english, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: marks)
        let sure = SpeechTranscriber(locale: MacEars.english, transcriptionOptions: [], reportingOptions: [], attributeOptions: marks)
        // The Mac keeps its speech files for all apps. Where they are missing it downloads them, once.
        do {
            if let need = try await AssetInventory.assetInstallationRequest(supporting: [fast, sure]) {
                let shown = Task { while !Task.isCancelled { let p = need.progress.fractionCompleted; await MainActor.run { fetching(p) }; try? await Task.sleep(for: .seconds(0.3)) } }
                defer { shown.cancel() }; try await need.downloadAndInstall()
            }
        } catch { throw Deaf.unready }
        guard let form = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [fast, sure]) else { throw Deaf.unready }
        self.form = form
        for one in [fast, sure] {
            let a = SpeechAnalyzer(modules: [one], options: .init(priority: .userInitiated, modelRetention: .whileInUse)), (input, feed) = AsyncStream<AnalyzerInput>.makeStream(); analyzers.append(a); feeds.append(feed)
            do { try await a.prepareToAnalyze(in: form); try await a.start(inputSequence: input) } catch { await free(); throw Deaf.broken(error.localizedDescription) }
        }
        listeners = [
            Task { [weak self] in do { for try await r in fast.results { self?.note(r, exact: false) } } catch { self?.failed() } },
            Task { [weak self] in do { for try await r in sure.results { self?.note(r, exact: true) } } catch {} },
        ]
    }
    private func free() async { let all = analyzers; analyzers = []; feeds = []; for a in all { await a.cancelAndFinishNow() }; listeners.forEach { $0.cancel() }; listeners = [] }
    private func failed() { if !analyzers.isEmpty { DispatchQueue.main.async(execute: lost) } }

    private func note(_ r: SpeechTranscriber.Result, exact isExact: Bool) {
        var words: [Timed] = []
        for run in r.text.runs {
            let s = String(r.text[run.range].characters), at = run.audioTimeRange ?? r.range, sure = run.transcriptionConfidence
            for (i, w) in s.split(separator: " ").enumerated() {
                // What follows without a space belongs to the word before it
                if i == 0, !s.hasPrefix(" "), !words.isEmpty { words[words.count - 1].word.text += w; continue }
                words.append(Timed(word: Word(text: String(w), sure: sure), start: at.start.seconds, end: at.end.seconds))
            }
        }
        // Its answers come in bursts of a dozen, a word longer each time. Only the last of a burst is told.
        let tell = lock.withLock {
            if isExact {
                for w in words { if w.end < lastExactEnd { exactSorted = false } else { lastExactEnd = w.end } }
                exact += words
            } else if r.isFinal {
                for w in words { if w.start < lastQuickStart { quickSorted = false } else { lastQuickStart = w.start } }
                quick += words; open = []
            } else { open = words.map(\.word) }
            // The exact words take the place of the quick ones, as far as the quick ones are settled
            let new = MacEars.merge(exact: exact, quick: quick, open: open, exactSorted: exactSorted, quickSorted: quickSorted)
            guard new != heard else { return false }; heard = new; defer { telling = true }; return !telling
        }
        if tell { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.told(self.lock.withLock { self.telling = false; return self.heard }) } }
    }
    // Pure merge helper shared with checks; uses binary search when monotonic and exact scan when out-of-order
    static func merge(exact: [Timed], quick: [Timed], open: [Word], exactSorted: Bool, quickSorted: Bool) -> Heard {
        let settled = quick.last?.end ?? 0
        let keptLimit = settled + 0.1
        var said: [Word] = []
        let from: Double
        if exactSorted {
            var lo = 0, hi = exact.count
            while lo < hi { let mid = (lo + hi) / 2; if exact[mid].end <= keptLimit { lo = mid + 1 } else { hi = mid } }
            said.reserveCapacity(lo + quick.count)
            for i in 0..<lo { said.append(exact[i].word) }
            from = lo > 0 ? exact[lo - 1].end : 0
        } else {
            var lastEnd: Double? = nil
            for t in exact where t.end <= keptLimit { said.append(t.word); lastEnd = t.end }
            from = lastEnd ?? 0
        }
        let startLimit = from - 0.05
        if quickSorted {
            var lo = 0, hi = quick.count
            while lo < hi { let mid = (lo + hi) / 2; if quick[mid].start < startLimit { lo = mid + 1 } else { hi = mid } }
            for i in lo..<quick.count { said.append(quick[i].word) }
        } else {
            for t in quick where t.start >= startLimit { said.append(t.word) }
        }
        return Heard(said: said, saying: open)
    }

    // MARK: The sound

    private func take(_ pcm: [Float]) {
        guard !pcm.isEmpty else { return }
        waiting.append(contentsOf: pcm)
        let beat = Int((form?.sampleRate ?? 16_000) * Sound.beat)
        while waiting.count - waitingHead >= beat {
            let part = Array(waiting[waitingHead..<(waitingHead + beat)])
            waitingHead += beat
            sound.add(part); hear(part)
        }
        if waitingHead == waiting.count {
            waiting.removeAll(keepingCapacity: true); waitingHead = 0
        } else if waitingHead >= 16_384 && waitingHead * 2 >= waiting.count {
            waiting.removeFirst(waitingHead); waitingHead = 0
        }
    }
    // Truncates toward zero after clamping to [-1, 1] and scaling by 32767, matching Int16(max(-1, min(1, x)) * 32_767)
    static func floatsToInt16(_ pcm: [Float], into dst: UnsafeMutablePointer<Int16>, scratch: inout [Float]) {
        let n = pcm.count; guard n > 0 else { return }
        if scratch.count < n { scratch = [Float](repeating: 0, count: n) }
        var lo: Float = -1, hi: Float = 1, scale: Float = 32_767
        pcm.withUnsafeBufferPointer { src in
            scratch.withUnsafeMutableBufferPointer { buf in
                vDSP_vclip(src.baseAddress!, 1, &lo, &hi, buf.baseAddress!, 1, vDSP_Length(n))
                vDSP_vsmul(buf.baseAddress!, 1, &scale, buf.baseAddress!, 1, vDSP_Length(n))
                vDSP_vfix16(buf.baseAddress!, 1, dst, 1, vDSP_Length(n))
            }
        }
    }
    private func hear(_ pcm: [Float]) {
        guard let form, let b = AVAudioPCMBuffer(pcmFormat: form, frameCapacity: AVAudioFrameCount(pcm.count)) else { return }; b.frameLength = b.frameCapacity
        if let to = b.int16ChannelData { MacEars.floatsToInt16(pcm, into: to[0], scratch: &scaleScratch) } else if let to = b.floatChannelData { to[0].update(from: pcm, count: pcm.count) }
        for f in feeds { f.yield(AnalyzerInput(buffer: b)) }
    }
    // As the recognizer wants it, whatever the microphone gives
    private var settings: [String: Any] { [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: form?.sampleRate ?? 16_000, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false] }

    // MARK: The microphone

    private static func allowed() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) { case .authorized: true; case .notDetermined: await AVCaptureDevice.requestAccess(for: .audio); default: false }
    }
    private func listen() throws {
        guard let mic = AVCaptureDevice.default(for: .audio), let input = try? AVCaptureDeviceInput(device: mic) else { throw Deaf.missing }
        let s = AVCaptureSession(), out = AVCaptureAudioDataOutput(); out.audioSettings = settings; out.setSampleBufferDelegate(self, queue: line)
        guard s.canAddInput(input), s.canAddOutput(out) else { throw Deaf.missing }
        s.addInput(input); s.addOutput(out); s.startRunning(); guard s.isRunning else { throw Deaf.missing }
        capture = s; opened = .now
        // Headphones taken off in the middle: the microphone the Mac turns to next goes on
        for (name, from) in [(AVCaptureDevice.wasDisconnectedNotification, mic as AnyObject), (AVCaptureSession.runtimeErrorNotification, s)] {
            watch.append(NotificationCenter.default.addObserver(forName: name, object: from, queue: nil) { [weak self] _ in self?.hand.async { self?.again() } })
        }
    }
    private func again() {
        guard capture != nil else { return }; let soon = Date.now.timeIntervalSince(opened) < 1; stop()
        do { if soon { throw Deaf.missing }; try listen() } catch { DispatchQueue.main.async(execute: lost) }
    }
    private func stop() { watch.forEach(NotificationCenter.default.removeObserver); watch = []; capture?.stopRunning(); capture = nil }
    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        if MacEars.samples(b, into: &pcmScratch) { take(pcmScratch) }
    }
    private static func samples(_ b: CMSampleBuffer, into x: inout [Float]) -> Bool {
        guard let d = CMSampleBufferGetDataBuffer(b) else { return false }
        let n = CMBlockBufferGetDataLength(d) / MemoryLayout<Float>.size
        if x.count != n { x = [Float](repeating: 0, count: n) }
        return n > 0 && CMBlockBufferCopyDataBytes(d, atOffset: 0, dataLength: n * MemoryLayout<Float>.size, destination: &x) == noErr
    }
    private static func samples(_ b: CMSampleBuffer) -> [Float] {
        var x: [Float] = []
        return samples(b, into: &x) ? x : []
    }
    // In the pieces and at the pace a microphone would give it
    private func play(_ file: URL) async throws {
        let asset = AVURLAsset(url: file), reader = try AVAssetReader(asset: asset); guard let track = try await asset.loadTracks(withMediaType: .audio).first else { throw Deaf.missing }
        let out = AVAssetReaderTrackOutput(track: track, outputSettings: settings), beat = Int((form?.sampleRate ?? 16_000) * Sound.beat); reader.add(out); reader.startReading()
        playing = Task.detached { [weak self] in
            var x: [Float] = [], more = true
            while !Task.isCancelled {
                while more, x.count < beat { if reader.status == .reading, let b = out.copyNextSampleBuffer() { x += MacEars.samples(b) } else { more = false } }
                // After the recording the room is quiet
                let part = more ? Array(x.prefix(beat)) : x + [Float](repeating: 0, count: beat - x.count); x = Array(x.dropFirst(beat))
                self?.line.async { self?.take(part) }; try? await Task.sleep(for: .seconds(Sound.beat))
            }
        }
    }
}
