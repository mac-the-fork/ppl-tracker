import AVFoundation
import UserNotifications

/// Short tones that play over music in headphones, briefly ducking it
/// (DESIGN 5, "Rest timer audio"). Used while the app is in the foreground.
@MainActor
final class RestCuePlayer {
    private var player: AVAudioPlayer?
    private lazy var warning = Self.tones([660], duration: 0.18)
    private lazy var done = Self.tones([880, 880], duration: 0.18)

    func play(_ cue: WorkoutSession.Cue) {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
            try session.setActive(true)
            player = try AVAudioPlayer(data: cue == .warning ? warning : done)
            player?.play()
        } catch {
            return
        }
        let length = player?.duration ?? 0.5
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(length + 0.3))
            // Lets the music come back to full volume.
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// A tiny mono 16-bit WAV of sine beeps with short gaps, generated in code
    /// so there's no sound file to bundle.
    static func tones(_ frequencies: [Double], duration: Double, gap: Double = 0.12) -> Data {
        let rate = 44_100.0
        var samples: [Int16] = []
        for (i, frequency) in frequencies.enumerated() {
            let count = Int(duration * rate)
            for n in 0..<count {
                let t = Double(n) / rate
                // Short fade in and out to avoid clicks.
                let envelope = min(1, min(t, duration - t) / 0.01)
                samples.append(Int16(sin(2 * .pi * frequency * t) * envelope * 0.5 * Double(Int16.max)))
            }
            if i < frequencies.count - 1 {
                samples.append(contentsOf: repeatElement(0, count: Int(gap * rate)))
            }
        }

        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let byteCount = UInt32(samples.count * 2)
        data.append(contentsOf: "RIFF".utf8); append(UInt32(36) + byteCount)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(rate)); append(UInt32(rate) * 2); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: "data".utf8); append(byteCount)
        for sample in samples { append(sample) }
        return data
    }
}

/// The rest-timer notification: the fallback when the phone is locked or the
/// app is in the background. Its sound plays through headphones.
@MainActor
enum RestNotifier {
    private static let id = "rest-timer"

    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func schedule(at date: Date, body: String) {
        cancel()
        let content = UNMutableNotificationContent()
        content.title = "Rest's up"
        content.body = body
        content.sound = .default
        content.interruptionLevel = .active
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }
}
