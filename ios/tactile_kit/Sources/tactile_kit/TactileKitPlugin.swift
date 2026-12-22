import AVFoundation
import CoreHaptics
import Flutter
import UIKit

/// Native iOS tactile engine for `tactile_kit` providing:
/// 1. Calibrated Apple Core Haptics (`CHHapticEngine`) with intensity +
///    sharpness control and automatic `UIImpactFeedbackGenerator` fallback.
/// 2. Zero-asset procedural PCM micro-audio via `AVAudioEngine` using
///    `AVAudioSession.Category.ambient` so music/podcasts are never interrupted
///    and the hardware silent switch is respected automatically.
public final class TactileKitPlugin: NSObject, FlutterPlugin {
    private static let sampleRate: Double = 44_100.0
    private static let playerPoolSize = 3

    private let hapticQueue = DispatchQueue(label: "dev.tactilekit.haptics", qos: .userInteractive)
    private let audioQueue = DispatchQueue(label: "dev.tactilekit.audio", qos: .userInteractive)

    private var hapticChannel: FlutterMethodChannel?
    private var soundChannel: FlutterMethodChannel?

    // Core Haptics state (accessed on `hapticQueue`).
    private let supportsCoreHaptics: Bool = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var hapticEngine: CHHapticEngine?
    private var engineNeedsStart: Bool = true

    // Procedural audio state (accessed on `audioQueue`).
    private var audioEngine: AVAudioEngine?
    private var audioConfigObserver: NSObjectProtocol?
    private var playerNodes: [AVAudioPlayerNode] = []
    private var nextPlayerIndex: Int = 0
    private var audioFormat: AVAudioFormat?
    private var pcmCache: [String: AVAudioPCMBuffer] = [:]

    deinit {
        if let observer = audioConfigObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = TactileKitPlugin()
        let haptics = FlutterMethodChannel(
            name: "dev.tactilekit/haptics",
            binaryMessenger: registrar.messenger()
        )
        let sound = FlutterMethodChannel(
            name: "dev.tactilekit/sound",
            binaryMessenger: registrar.messenger()
        )
        instance.hapticChannel = haptics
        instance.soundChannel = sound
        registrar.addMethodCallDelegate(instance, channel: haptics)
        registrar.addMethodCallDelegate(instance, channel: sound)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        hapticChannel?.setMethodCallHandler(nil)
        soundChannel?.setMethodCallHandler(nil)
        hapticChannel = nil
        soundChannel = nil

        hapticQueue.async { [weak self] in
            self?.hapticEngine?.stop(completionHandler: nil)
            self?.hapticEngine = nil
            self?.engineNeedsStart = true
        }
        audioQueue.async { [weak self] in
            self?.teardownAudioEngine(clearCache: true)
        }
    }

    private func teardownAudioEngine(clearCache: Bool) {
        if let observer = audioConfigObserver {
            NotificationCenter.default.removeObserver(observer)
            audioConfigObserver = nil
        }
        for node in playerNodes {
            node.stop()
        }
        audioEngine?.stop()
        playerNodes.removeAll()
        audioEngine = nil
        audioFormat = nil
        if clearCache {
            pcmCache.removeAll()
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "trigger":
            let event = (args?["event"] as? String) ?? "none"
            let rawIntensity = (args?["intensity"] as? NSNumber)?.floatValue ?? 1.0
            if event == "none" || !rawIntensity.isFinite || rawIntensity <= 0.0 {
                result(true)
                return
            }
            let intensity = min(max(rawIntensity, 0.0), 1.0)
            triggerHaptic(event: event, intensity: intensity)
            result(true)
        case "play":
            let event = (args?["event"] as? String) ?? "none"
            let rawVolume = (args?["volume"] as? NSNumber)?.floatValue ?? 1.0
            if event == "none" || !rawVolume.isFinite || rawVolume <= 0.0 {
                result(true)
                return
            }
            let volume = min(max(rawVolume, 0.0), 1.0)
            playMicroSound(event: event, volume: volume)
            result(true)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Core Haptics

    private func triggerHaptic(event: String, intensity: Float) {
        guard supportsCoreHaptics else {
            triggerFallbackHaptic(event: event, intensity: intensity)
            return
        }

        hapticQueue.async { [weak self] in
            guard let self else { return }
            do {
                let engine = try self.ensureHapticEngine()
                guard let pattern = try self.buildHapticPattern(event: event, intensity: intensity) else {
                    return
                }
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
            } catch {
                self.engineNeedsStart = true
                self.triggerFallbackHaptic(event: event, intensity: intensity)
            }
        }
    }

    private func ensureHapticEngine() throws -> CHHapticEngine {
        if let existing = hapticEngine {
            if engineNeedsStart {
                try existing.start()
                engineNeedsStart = false
            }
            return existing
        }

        let engine = try CHHapticEngine()
        engine.isAutoShutdownEnabled = true
        engine.stoppedHandler = { [weak self] _ in
            self?.hapticQueue.async {
                self?.engineNeedsStart = true
            }
        }
        engine.resetHandler = { [weak self] in
            self?.hapticQueue.async {
                self?.engineNeedsStart = true
            }
        }
        try engine.start()
        hapticEngine = engine
        engineNeedsStart = false
        return engine
    }

    private func buildHapticPattern(event: String, intensity: Float) throws -> CHHapticPattern? {
        func transient(at time: TimeInterval, intensity i: Float, sharpness s: Float) -> CHHapticEvent {
            return CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: min(max(i, 0.05), 1.0)),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: min(max(s, 0.05), 1.0)),
                ],
                relativeTime: time
            )
        }

        let events: [CHHapticEvent]
        switch event {
        case "tick":
            events = [
                transient(
                    at: 0.0,
                    intensity: 0.35 + 0.65 * intensity,
                    sharpness: 0.72 + 0.25 * intensity
                )
            ]
        case "tap":
            events = [
                transient(
                    at: 0.0,
                    intensity: 0.55 + 0.40 * intensity,
                    sharpness: 0.65
                )
            ]
        case "thud":
            events = [
                transient(
                    at: 0.0,
                    intensity: 0.65 + 0.35 * intensity,
                    sharpness: 0.15
                )
            ]
        case "confirm":
            events = [
                transient(at: 0.0, intensity: 0.60 * intensity, sharpness: 0.55),
                transient(at: 0.08, intensity: 1.0 * intensity, sharpness: 0.85),
            ]
        case "error":
            events = [
                transient(at: 0.0, intensity: 0.85 * intensity, sharpness: 0.75),
                transient(at: 0.08, intensity: 0.85 * intensity, sharpness: 0.75),
                transient(at: 0.16, intensity: 1.0 * intensity, sharpness: 0.40),
            ]
        default:
            return nil
        }
        return try CHHapticPattern(events: events, parameters: [])
    }

    private func triggerFallbackHaptic(event: String, intensity: Float) {
        DispatchQueue.main.async {
            switch event {
            case "tick":
                let gen = UISelectionFeedbackGenerator()
                gen.selectionChanged()
            case "tap":
                let gen = UIImpactFeedbackGenerator(style: .light)
                gen.impactOccurred(intensity: CGFloat(intensity))
            case "thud":
                let gen = UIImpactFeedbackGenerator(style: .soft)
                gen.impactOccurred(intensity: CGFloat(intensity))
            case "confirm":
                let gen = UINotificationFeedbackGenerator()
                gen.notificationOccurred(.success)
            case "error":
                let gen = UINotificationFeedbackGenerator()
                gen.notificationOccurred(.error)
            default:
                break
            }
        }
    }

    // MARK: - Zero-Asset Procedural Micro-Audio

    private func playMicroSound(event: String, volume: Float) {
        let cacheKey: String
        if event == "tick" {
            let bucket = min(max(Int((volume * 3.0).rounded()), 0), 3)
            cacheKey = "tick_\(bucket)"
        } else {
            cacheKey = event
        }

        audioQueue.async { [weak self] in
            guard let self else { return }
            do {
                let (engine, format) = try self.ensureAudioEngine()
                let buffer: AVAudioPCMBuffer
                if let cached = self.pcmCache[cacheKey] {
                    buffer = cached
                } else {
                    guard let synthesized = self.synthesize(event: event, intensity: volume, format: format) else {
                        return
                    }
                    self.pcmCache[cacheKey] = synthesized
                    buffer = synthesized
                }

                if !engine.isRunning {
                    try engine.start()
                }
                guard !self.playerNodes.isEmpty else { return }
                let node = self.playerNodes[self.nextPlayerIndex]
                self.nextPlayerIndex = (self.nextPlayerIndex + 1) % self.playerNodes.count

                node.stop()
                node.volume = min(max(0.25 + 0.75 * volume, 0.1), 1.0)
                node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
                node.play()
            } catch {
                // Gracefully swallow audio route/session errors so UI never breaks.
            }
        }
    }

    private func ensureAudioEngine() throws -> (AVAudioEngine, AVAudioFormat) {
        if let engine = audioEngine, let format = audioFormat {
            return (engine, format)
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try session.setActive(true, options: [])

        guard let format = AVAudioFormat(
            standardFormatWithSampleRate: Self.sampleRate,
            channels: 1
        ) else {
            throw NSError(domain: "dev.tactilekit", code: -1)
        }

        let engine = AVAudioEngine()
        var nodes: [AVAudioPlayerNode] = []
        for _ in 0..<Self.playerPoolSize {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            nodes.append(node)
        }
        engine.prepare()
        try engine.start()

        audioConfigObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] _ in
            self?.audioQueue.async {
                self?.teardownAudioEngine(clearCache: false)
            }
        }

        audioEngine = engine
        audioFormat = format
        playerNodes = nodes
        return (engine, format)
    }

    private func synthesize(
        event: String,
        intensity: Float,
        format: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        let samples: [Float]
        switch event {
        case "tick":
            let baseFreq = 1350.0 + 750.0 * Double(intensity)
            samples = renderBurst(
                durationMs: 14,
                startFreq: baseFreq,
                endFreq: baseFreq * 0.55,
                decayMs: 2.6,
                gain: 0.52
            )
        case "tap":
            samples = renderBurst(
                durationMs: 18,
                startFreq: 1050.0,
                endFreq: 420.0,
                decayMs: 3.8,
                gain: 0.58
            )
        case "thud":
            samples = renderBurst(
                durationMs: 38,
                startFreq: 250.0,
                endFreq: 95.0,
                decayMs: 9.5,
                gain: 0.65
            )
        case "confirm":
            let first = renderTone(durationMs: 34, freq: 880.0, decayMs: 11.0, gain: 0.42)
            let gap = [Float](repeating: 0.0, count: Int((Self.sampleRate * 0.042).rounded()))
            let second = renderTone(durationMs: 75, freq: 1318.5, decayMs: 24.0, gain: 0.52)
            samples = first + gap + second
        case "error":
            let first = renderBurst(durationMs: 32, startFreq: 310.0, endFreq: 220.0, decayMs: 9.0, gain: 0.58)
            let gap = [Float](repeating: 0.0, count: Int((Self.sampleRate * 0.048).rounded()))
            let second = renderBurst(durationMs: 44, startFreq: 230.0, endFreq: 150.0, decayMs: 12.0, gain: 0.65)
            samples = first + gap + second
        default:
            return nil
        }

        guard !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(
                pcmFormat: format,
                frameCapacity: AVAudioFrameCount(samples.count)
              ),
              let channelData = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for i in 0..<samples.count {
            channelData[i] = samples[i]
        }
        return buffer
    }

    private func renderBurst(
        durationMs: Int,
        startFreq: Double,
        endFreq: Double,
        decayMs: Double,
        gain: Double
    ) -> [Float] {
        let count = Int(Self.sampleRate * Double(durationMs) / 1000.0)
        guard count > 0 else { return [] }
        var out = [Float](repeating: 0.0, count: count)
        var phase = 0.0
        for i in 0..<count {
            let tMs = (Double(i) * 1000.0) / Self.sampleRate
            let progress = Double(i) / Double(max(count, 1))
            let freq = startFreq + (endFreq - startFreq) * progress
            phase += 2.0 * Double.pi * freq / Self.sampleRate
            let attack = min(tMs / 0.8, 1.0)
            let env = attack * exp(-tMs / decayMs)
            out[i] = Float(min(max(sin(phase) * env * gain, -1.0), 1.0))
        }
        return out
    }

    private func renderTone(
        durationMs: Int,
        freq: Double,
        decayMs: Double,
        gain: Double
    ) -> [Float] {
        let count = Int(Self.sampleRate * Double(durationMs) / 1000.0)
        guard count > 0 else { return [] }
        var out = [Float](repeating: 0.0, count: count)
        for i in 0..<count {
            let tSec = Double(i) / Self.sampleRate
            let tMs = tSec * 1000.0
            let attack = min(tMs / 2.0, 1.0)
            let env = attack * exp(-tMs / decayMs)
            let wave = 0.78 * sin(2.0 * Double.pi * freq * tSec) +
                0.22 * sin(2.0 * Double.pi * (freq * 2.0) * tSec)
            out[i] = Float(min(max(wave * env * gain, -1.0), 1.0))
        }
        return out
    }
}
