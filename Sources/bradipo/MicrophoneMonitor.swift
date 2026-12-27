import BradipoCore
import CoreAudio
import Darwin
import Foundation

@MainActor
final class MicrophoneMonitor {
    private let inputStreams = PropertyAddress(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput)
    private static let inputDevices = PropertyAddress(kAudioProcessPropertyDevices, scope: kAudioObjectPropertyScopeInput)
    /// The process whose recording was the last meeting found.
    private var lastRecorder: AudioHardwareProcess?

    /// The meeting that a process recording from a running microphone makes, or nil if there's none. Recording by the
    /// apps whose identifiers are in `ignoredApps` doesn't count.
    func meetingCause(ignoring ignoredApps: Set<String>) -> MeetingCause? {
        func cause(_ process: AudioHardwareProcess) -> MeetingCause? {
            guard Self.usesRunningMicrophone(process) else { return nil }
            let app = NamedApp(process)
            if let app, ignoredApps.contains(app.id) { return nil }
            lastRecorder = process
            return .microphone(app)
        }
        // During a call the same process keeps recording, so check it first. It's checked and named like the others, as
        // its object ID can belong to another process once the audio service restarts.
        if let lastRecorder, let cause = cause(lastRecorder) { return cause }
        lastRecorder = nil
        // Reading every audio client is costly, so skip it unless a device with input streams is running.
        // This assumes recorders use a listed device: Core Audio's device list leaves out hidden devices.
        if let devices = try? AudioHardwareSystem.shared.devices,
           !devices.contains(where: isRunningMicrophone) { return nil }
        for process in (try? AudioHardwareSystem.shared.processes) ?? [] {
            if let cause = cause(process) { return cause }
        }
        return nil
    }

    /// Every app recording from a running microphone, ignored or not, with an entry for each recording process.
    static func recordingApps() -> [NamedApp] {
        let processes = (try? AudioHardwareSystem.shared.processes) ?? []
        return processes.filter(usesRunningMicrophone).compactMap(NamedApp.init)
    }

    private func isRunningMicrophone(_ device: AudioHardwareDevice) -> Bool {
        // A device's stream configuration can change without a device-list change, so read it each time.
        // Rule a device out only when it's known to be idle or to have no input streams,
        // so an error costs a scan rather than a missed meeting.
        // Check the streams first: asking the speakers whether they're running can block for about 150 ms
        // while a voice-processing call starts or stops.
        (try? device.propertyDataSize(address: inputStreams)) != 0
            && (try? device.isRunningInAProcess) != false
    }

    private static func usesRunningMicrophone(_ process: AudioHardwareProcess) -> Bool {
        // CoreSpeech can still report running input after dictation releases the mic.
        // Check the devices used for input so headset playback alone can't delay a break.
        guard (try? process.isRunningInput) == true,
              let data = try? process.propertyData(address: inputDevices) else { return false }
        var ids = [AudioObjectID](repeating: 0, count: data.count / MemoryLayout<AudioObjectID>.stride)
        _ = ids.withUnsafeMutableBytes { data.copyBytes(to: $0) }
        return ids.contains { (try? AudioHardwareDevice(id: $0).isRunningInAProcess) == true }
    }
}

extension NamedApp {
    /// Names the app behind an audio process. Core Audio often lists a helper, such as Discord Helper for Discord.
    init?(_ process: AudioHardwareProcess) {
        self.init(executablePath: (try? process.pid).flatMap(Self.executablePath), bundleID: try? process.bundleID)
    }

    private static func executablePath(of pid: pid_t) -> String? {
        // `NSRunningApplication` only knows apps, not the helpers and daemons that often do the recording.
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        if length > 0 { return String(decoding: path.prefix(Int(length)), as: UTF8.self) }
        // That fails once an update replaces the executable of an app that's still running.
        // The path the process started from follows the argument count in its arguments, but can be relative.
        var mib = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0 else { return nil }
        var arguments = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &arguments, &size, nil, 0) == 0, size > 4 else { return nil }
        let started = String(decoding: arguments[4..<size].prefix { $0 != 0 }, as: UTF8.self)
        return started.hasPrefix("/") ? started : nil
    }
}
