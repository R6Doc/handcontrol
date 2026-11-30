import AppKit
import Foundation
import Observation
import os

/// Holds the newest value only. The camera queue overwrites it; the main actor drains it.
/// Guarantees at most one pending main-thread hop, so UI work can never back up the pipeline.
final class LatestValueBox<Value: Sendable>: Sendable {
    private struct State { var value: Value?; var scheduled = false }
    private let lock = OSAllocatedUnfairLock(initialState: State())

    /// Returns true if the caller should schedule a drain.
    func put(_ value: Value) -> Bool {
        lock.withLock { state -> Bool in
            state.value = value
            if state.scheduled { return false }
            state.scheduled = true
            return true
        }
    }

    func take() -> Value? {
        lock.withLock { state -> Value? in
            state.scheduled = false
            defer { state.value = nil }
            return state.value
        }
    }
}

@MainActor @Observable
final class AppState {
    enum Status: Equatable {
        case idle, starting, running, permissionDenied
        case failed(String)
    }

    private(set) var status: Status = .idle
    /// Newest tracking result; drives the overlay.
    private(set) var latest: HandTrackingResult?
    /// Throttled numbers for the HUD, so text doesn't re-render every frame.
    private(set) var stats = TrackingStats()

    private(set) var controlConfig = ControlConfig()
    private(set) var controlStatus = ControlStatus()
    private(set) var accessibilityGranted = AccessibilityPermission.isGranted
    /// Brief on-screen confirmation of a desktop switch / emergency stop.
    private(set) var banner: String?
    private(set) var isRecordingShortcut = false

    @ObservationIgnored let camera = CameraManager()
    @ObservationIgnored private let tracker = HandTracker()
    @ObservationIgnored private let pipeline = ControlPipeline()
    @ObservationIgnored private let mailbox = LatestValueBox<FrameUpdate>()
    @ObservationIgnored private var lastStatsUpdate: CFTimeInterval = 0
    @ObservationIgnored private var seenEventID = 0
    @ObservationIgnored private var shortcutRecorder: Any?
    @ObservationIgnored private var bannerTask: Task<Void, Never>?
    @ObservationIgnored private var activity: NSObjectProtocol?

    init() {
        let tracker = tracker
        let pipeline = pipeline
        let mailbox = mailbox
        camera.frameHandler = { [weak self] frame in
            // Camera queue: track -> control -> hand the newest result to the UI.
            let result = tracker.track(frame)
            let control = pipeline.process(result)
            if mailbox.put(FrameUpdate(tracking: result, control: control)) {
                Task { @MainActor [weak self] in self?.drain() }
            }
        }
        if let data = UserDefaults.standard.data(forKey: Self.configKey),
           var saved = try? JSONDecoder().decode(ControlConfig.self, from: data) {
            saved.isEnabled = false
            controlConfig = saved
            pipeline.setConfig(saved)
        }
        installEmergencyStop()
        // Never leave a mouse button held down when quitting.
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                               object: nil, queue: .main) { [pipeline] _ in
            pipeline.setConfig(ControlConfig())
        }
    }

    private static let configKey = "controlConfig.v1"

    // MARK: Camera

    func start() async {
        guard status != .running, status != .starting else { return }
        status = .starting
        do {
            try await camera.start()
            status = .running
            // Keep tracking at full rate even if the window is covered or the app is in the background.
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .latencyCritical], reason: "Hand tracking")
        } catch CameraManager.CameraError.accessDenied {
            status = .permissionDenied
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    func stop() {
        updateConfig { $0.isEnabled = false }
        camera.stop()
        latest = nil
        status = .idle
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }

    // MARK: Control

    func updateConfig(_ change: (inout ControlConfig) -> Void) {
        var config = controlConfig
        change(&config)
        controlConfig = config
        pipeline.setConfig(config)
        var persisted = config
        persisted.isEnabled = false   // control always starts off
        if let data = try? JSONEncoder().encode(persisted) {
            UserDefaults.standard.set(data, forKey: Self.configKey)
        }
    }

    // MARK: Shortcut recording

    func beginRecordingShortcut() {
        guard !isRecordingShortcut else { return }
        isRecordingShortcut = true
        shortcutRecorder = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let characters = event.charactersIgnoringModifiers
            Task { @MainActor in
                self?.finishRecording(keyCode: keyCode, modifiers: modifiers, characters: characters)
            }
            return nil
        }
    }

    private func finishRecording(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) {
        stopRecording()
        // Plain Esc cancels.
        if keyCode == 53, modifiers.isDisjoint(with: [.control, .option, .shift, .command]) { return }
        let shortcut = KeyShortcut.recorded(keyCode: keyCode, modifiers: modifiers, characters: characters)
        updateConfig { $0.fistShortcut = shortcut }
    }

    func stopRecording() {
        if let shortcutRecorder { NSEvent.removeMonitor(shortcutRecorder) }
        shortcutRecorder = nil
        isRecordingShortcut = false
    }

    func setControlEnabled(_ enabled: Bool) {
        refreshAccessibility()
        if enabled && !accessibilityGranted {
            AccessibilityPermission.requestPrompt()
            return
        }
        updateConfig { $0.isEnabled = enabled }
    }

    func refreshAccessibility() {
        let granted = AccessibilityPermission.isGranted
        if granted != accessibilityGranted { accessibilityGranted = granted }
    }

    func requestAccessibility() {
        AccessibilityPermission.requestPrompt()
    }

    /// Ctrl+Option+Esc, from any app.
    func emergencyStop() {
        guard controlConfig.isEnabled else { return }
        updateConfig { $0.isEnabled = false }
        show("Control stopped")
    }

    private func installEmergencyStop() {
        func isStopCombo(_ event: NSEvent) -> Bool {
            event.keyCode == 53 && event.modifierFlags.contains([.control, .option])
        }
        NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard isStopCombo(event) else { return }
            Task { @MainActor in self?.emergencyStop() }
        }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard isStopCombo(event) else { return event }
            Task { @MainActor in self?.emergencyStop() }
            return nil
        }
    }

    // MARK: Per-frame UI updates

    private func drain() {
        guard let update = mailbox.take(), status == .running else { return }
        latest = update.tracking

        if update.control != controlStatus {
            if let event = update.control.event, event.id != seenEventID {
                seenEventID = event.id
                show(event.text)
            }
            controlStatus = update.control
        }

        let now = CameraFrame.now()
        if now - lastStatsUpdate >= 0.25 {
            lastStatsUpdate = now
            let hands = update.tracking.hands
            let new = TrackingStats(fps: update.tracking.fps, latencyMs: update.tracking.latencyMs,
                                    processingMs: update.tracking.processingMs,
                                    confidence: hands.isEmpty ? 0
                                        : hands.map(\.confidence).reduce(0, +) / Float(hands.count),
                                    handCount: hands.count)
            if new != stats { stats = new }
        }
    }

    private func show(_ text: String) {
        banner = text
        bannerTask?.cancel()
        bannerTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self?.banner = nil }
        }
    }
}
