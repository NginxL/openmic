import AVFoundation
import SwiftUI

/// Reads the mic level while recording, only to draw the live waveform. Audio is never stored.
@MainActor
final class AudioMeter: ObservableObject {
    static let barCount = 22
    @Published private(set) var levels = Array(repeating: CGFloat(0), count: AudioMeter.barCount)

    private var engine: AVAudioEngine?
    private var wanted = false

    func start() {
        wanted = true
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            Task { @MainActor in if ok && self.wanted { self.run() } }
        }
    }

    func stop() {
        wanted = false
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        levels = Array(repeating: 0, count: AudioMeter.barCount)
    }

    private func run() {
        guard engine == nil else { return }
        let e = AVAudioEngine()
        let input = e.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { return }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buf, _ in
            guard let ch = buf.floatChannelData?[0] else { return }
            let n = Int(buf.frameLength)
            var sum: Float = 0
            for i in 0..<n { sum += ch[i] * ch[i] }
            let rms = sqrt(sum / Float(max(n, 1)))
            let db = 20 * log10(max(rms, 1e-6))
            let level = CGFloat(max(0, min(1, (db + 50) / 40)))
            Task { @MainActor in self.push(level) }
        }
        do { try e.start(); engine = e } catch { NSLog("[openmic] meter: \(error)") }
    }

    /// Fake speech levels for README screenshots.
    func simulate() {
        levels = (0..<AudioMeter.barCount).map { i -> CGFloat in
            let wave: Double = abs(sin(Double(i) * 0.55))
            let damp: Double = i % 3 == 0 ? 0.6 : 1
            return CGFloat(0.25 + 0.6 * wave * damp)
        }
    }

    private func push(_ v: CGFloat) {
        levels.removeFirst()
        levels.append(v)
    }
}
