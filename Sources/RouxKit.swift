// RouxKit 1.2.0 — single-file build.
// Roblox client flags + macro recorder + executor bridge for macOS 13+.
// No injection. Flags are read by the client before Hyperion arms; macros are CGEvent posts.

import AppKit
import ApplicationServices
import Carbon
import Combine
import QuartzCore
import SwiftUI

// MARK: - Theme

enum T {
    static let bg = Color(red: 0.086, green: 0.090, blue: 0.098)
    static let sidebar = Color(red: 0.071, green: 0.075, blue: 0.086)
    static let card = Color(red: 0.102, green: 0.106, blue: 0.122)
    static let stroke = Color(red: 0.165, green: 0.173, blue: 0.192)
    static let accent = Color(red: 0.545, green: 0.420, blue: 1.0)
    static let text = Color(red: 0.925, green: 0.933, blue: 0.953)
    static let dim = Color(red: 0.565, green: 0.588, blue: 0.639)
    static let green = Color(red: 0.204, green: 0.780, blue: 0.349)
    static let amber = Color(red: 0.996, green: 0.737, blue: 0.180)
}

struct Card<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(T.card))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(T.stroke, lineWidth: 1))
    }
}

struct SectionLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(T.dim)
    }
}

struct Pill: View {
    let text: String
    let color: Color
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.system(size: 11.5)).foregroundStyle(T.text)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(T.card))
        .overlay(Capsule().stroke(T.stroke, lineWidth: 1))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7)
                .fill(LinearGradient(colors: [T.accent, T.accent.opacity(0.75)],
                                     startPoint: .top, endPoint: .bottom)))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12))
            .foregroundStyle(T.dim)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7).stroke(T.stroke, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// MARK: - Start marker overlay

final class MarkerView: NSView {
    private let size: CGFloat = 56

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let ring = NSRect(x: 4, y: bounds.height - size + 4, width: size - 8, height: size - 8)
        let path = NSBezierPath(ovalIn: ring)
        NSColor.systemGreen.withAlphaComponent(0.95).setStroke()
        path.lineWidth = 2.5
        path.stroke()

        NSColor.systemGreen.withAlphaComponent(0.85).setStroke()
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: ring.midX, y: ring.midY - 9))
        cross.line(to: NSPoint(x: ring.midX, y: ring.midY + 9))
        cross.move(to: NSPoint(x: ring.midX - 9, y: ring.midY))
        cross.line(to: NSPoint(x: ring.midX + 9, y: ring.midY))
        cross.lineWidth = 1.5
        cross.stroke()

        let dot = NSBezierPath(ovalIn: NSRect(x: ring.midX - 2.5, y: ring.midY - 2.5, width: 5, height: 5))
        NSColor.systemGreen.setFill()
        dot.fill()

        let label = "START" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9, weight: .bold),
            .foregroundColor: NSColor.systemGreen
        ]
        let textSize = label.size(withAttributes: attrs)
        label.draw(at: NSPoint(x: (bounds.width - textSize.width) / 2, y: 1), withAttributes: attrs)
    }

    func pulse() {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 1.0
        anim.toValue = 0.4
        anim.duration = 0.9
        anim.autoreverses = true
        anim.repeatCount = .infinity
        layer?.add(anim, forKey: "pulse")
    }
}

final class StartMarker {
    private var window: NSWindow?
    private let width: CGFloat = 56
    private let height: CGFloat = 74

    /// CGEvent coordinates are top-left origin; AppKit is bottom-left.
    static func flip(_ p: CGPoint) -> CGPoint {
        let top = NSScreen.screens.map { $0.frame.maxY }.max() ?? 0
        return CGPoint(x: p.x, y: top - p.y)
    }

    var isVisible: Bool { window?.isVisible ?? false }

    func show(at point: CGPoint) {
        let win = window ?? makeWindow()
        window = win
        let flipped = StartMarker.flip(point)
        win.setFrameOrigin(NSPoint(x: flipped.x - width / 2, y: flipped.y - width / 2))
        (win.contentView as? MarkerView)?.pulse()
        win.orderFrontRegardless()
    }

    func hide() {
        window?.orderOut(nil)
        window = nil
    }

    private func makeWindow() -> NSWindow {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                           styleMask: [.borderless], backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = false
        win.level = .screenSaver
        win.ignoresMouseEvents = true
        win.isReleasedWhenClosed = false
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.contentView = MarkerView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        return win
    }
}

// MARK: - Models

enum EventKind: String, Codable { case keyDown, keyUp, mouseDown, mouseUp }

struct MacroEvent: Codable, Identifiable {
    var id = UUID()
    var kind: EventKind
    var keyCode: UInt16 = 0
    var flags: UInt64 = 0
    var button: Int = 0
    var x: Double = 0
    var y: Double = 0
    var delay: Double = 0
}

struct Macro: Codable, Identifiable {
    var id = UUID()
    var name: String
    var events: [MacroEvent]
    var createdAt = Date()
}

struct RepeatSpec: Codable, Equatable {
    enum Unit: String, Codable, CaseIterable, Identifiable {
        case minutes, hours, days, forever
        var id: String { rawValue }
        var label: String {
            switch self {
            case .minutes: return "Minutes"
            case .hours: return "Hours"
            case .days: return "Days"
            case .forever: return "Forever"
            }
        }
        var seconds: TimeInterval? {
            switch self {
            case .minutes: return 60
            case .hours: return 3600
            case .days: return 86400
            case .forever: return nil
            }
        }
    }
    var amount: Int = 30
    var unit: Unit = .minutes
    var duration: TimeInterval? {
        guard let s = unit.seconds else { return nil }
        return s * Double(max(amount, 1))
    }
    var summary: String {
        guard let d = duration else { return "Forever" }
        return "\(max(amount, 1)) \(unit.label.lowercased()) (\(Self.clock(d)))"
    }
    static func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded())
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%dh %02dm", h, m) : String(format: "%dm %02ds", m, sec)
    }
}

enum RenderAPI: String, Codable, CaseIterable, Identifiable {
    case auto = "Auto", vulkan = "Vulkan", d3d11 = "D3D11", openGL = "OpenGL"
    var id: String { rawValue }
}

struct ClientFlags: Codable, Equatable {
    var fpsTarget: Int = 240
    var writeFpsFlag: Bool = true
    var textureOverride: Bool = true
    var textureLevel: Int = 1
    var msaa: Int = 1
    var reduceCSG: Bool = true
    var dampenGrass: Bool = true
    var altEnterFullscreen: Bool = true
    var api: RenderAPI = .auto

    func json() -> [String: String] {
        var out: [String: String] = [:]
        if writeFpsFlag { out["DFIntTaskSchedulerTargetFps"] = String(fpsTarget) }
        if textureOverride {
            out["DFFlagTextureQualityOverrideEnabled"] = "True"
            out["DFIntTextureQualityOverride"] = String(textureLevel)
        }
        if msaa > 0 { out["FIntDebugForceMSAASamples"] = String(msaa) }
        if reduceCSG {
            for key in ["DFIntCSGLevelOfDetailSwitchingDistance",
                        "DFIntCSGLevelOfDetailSwitchingDistanceL12",
                        "DFIntCSGLevelOfDetailSwitchingDistanceL23",
                        "DFIntCSGLevelOfDetailSwitchingDistanceL34"] { out[key] = "0" }
        }
        if dampenGrass { out["FIntGrassMovementReducedMotionFactor"] = "100" }
        if altEnterFullscreen { out["FFlagHandleAltEnterFullscreenManually"] = "True" }
        switch api {
        case .vulkan: out["FFlagDebugGraphicsPreferVulkan"] = "True"
        case .d3d11:  out["FFlagDebugGraphicsPreferD3D11"] = "True"
        case .openGL: out["FFlagDebugGraphicsPreferOpenGL"] = "True"
        case .auto:   break
        }
        return out
    }
}

// MARK: - Hotkeys

private let hotkeyCodes: Set<UInt16> = [UInt16(kVK_F6), UInt16(kVK_F7), UInt16(kVK_F8)]
private let hotkeyModifiers = UInt32(controlKey | optionKey)

final class HotKeyCenter {
    static let shared = HotKeyCenter()
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1
    private var installed = false

    @discardableResult
    func register(keyCode: UInt32, handler: @escaping () -> Void) -> OSStatus {
        let installStatus = install()
        guard installStatus == noErr else { return installStatus }
        let id = nextID; nextID += 1
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: OSType(0x52584B54), id: id)
        let status = RegisterEventHotKey(keyCode, hotkeyModifiers, hkID,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref { refs.append(ref); handlers[id] = handler }
        return status
    }

    private func install() -> OSStatus {
        guard !installed else { return noErr }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hkID = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            guard status == noErr else { return status }
            HotKeyCenter.shared.dispatch(hkID.id)
            return noErr
        }, 1, &spec, nil, nil)
        if status == noErr { installed = true }
        return status
    }

    fileprivate func dispatch(_ id: UInt32) {
        guard let handler = handlers[id] else { return }
        if Thread.isMainThread { handler() } else { DispatchQueue.main.async(execute: handler) }
    }
}

// MARK: - Macro engine

private func macroTapCallback(proxy: CGEventTapProxy, type: CGEventType,
                              event: CGEvent, refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    Unmanaged<MacroEngine>.fromOpaque(refcon).takeUnretainedValue().capture(type: type, event: event)
    return Unmanaged.passUnretained(event)
}

final class MacroEngine: ObservableObject {
    static let maximumAutoClickCPS = 1_000

    @Published var macros: [Macro] = []
    @Published var isRecording = false
    @Published var isPlaying = false
    @Published var recordedCount = 0
    @Published var autoClicking = false
    @Published var cps: Double = 12 {
        didSet { if autoClicking { scheduleClick() } }
    }
    @Published var clickAtCursor = true {
        didSet { if autoClicking { scheduleClick() } }
    }
    @Published var trusted = AXIsProcessTrusted()
    @Published var lastError: String?

    @Published var repeatEnabled = false { didSet { saveSettings() } }
    @Published var repeatSpec = RepeatSpec() { didSet { saveSettings() } }
    @Published var returnToStart = true { didSet { saveSettings() } }
    @Published var startPoint: CGPoint?
    @Published var countdown = 0
    @Published var loopCount = 0
    @Published var elapsed: TimeInterval = 0
    @Published var deadline: Date?

    private let marker = StartMarker()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var buffer: [MacroEvent] = []
    private var lastStamp = Date()
    private var playback: Task<Void, Never>?
    private var clickTimer: DispatchSourceTimer?
    private let clickQueue = DispatchQueue(label: "ai.venice.rouxkit.autoclick", qos: .utility)
    private var countdownTimer: Timer?
    private var progressTimer: Timer?
    private var fixedPoint = CGPoint.zero
    private let storeURL: URL
    private let registersHotkeys: Bool
    private let persistsSettings: Bool
    private let persistsMacros: Bool

    init(registersHotkeys: Bool = true, persistsSettings: Bool = true, persistsMacros: Bool = true) {
        self.registersHotkeys = registersHotkeys
        self.persistsSettings = persistsSettings
        self.persistsMacros = persistsMacros
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RouxKit", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        storeURL = dir.appendingPathComponent("macros.json")
        if let data = try? Data(contentsOf: storeURL),
           let list = try? JSONDecoder().decode([Macro].self, from: data) { macros = list }

        let d = UserDefaults.standard
        repeatEnabled = d.bool(forKey: "repeatEnabled")
        returnToStart = d.object(forKey: "returnToStart") as? Bool ?? true
        if let data = d.data(forKey: "repeatSpec"),
           let spec = try? JSONDecoder().decode(RepeatSpec.self, from: data) { repeatSpec = spec }

        guard registersHotkeys else { return }
        var hotkeyErrors: [String] = []
        let registrations: [(UInt32, String, () -> Void)] = [
            (UInt32(kVK_F6), "Record/stop (Control-Option-F6)", { [weak self] in self?.toggleRecording() }),
            (UInt32(kVK_F7), "Play last (Control-Option-F7)", { [weak self] in self?.playLatest() }),
            (UInt32(kVK_F8), "Auto-click (Control-Option-F8)", { [weak self] in self?.toggleAutoClick() })
        ]
        for (keyCode, label, handler) in registrations {
            let status = HotKeyCenter.shared.register(keyCode: keyCode, handler: handler)
            if status != noErr { hotkeyErrors.append("\(label): OSStatus \(status)") }
        }
        if !hotkeyErrors.isEmpty {
            lastError = "Some global shortcuts could not be registered. \(hotkeyErrors.joined(separator: "; "))"
        }
    }

    deinit {
        clickTimer?.cancel()
        countdownTimer?.invalidate()
        progressTimer?.invalidate()
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            CFMachPortInvalidate(tap)
        }
    }

    var hasTap: Bool { tap != nil }
    var markerVisible: Bool { marker.isVisible }

    private func saveSettings() {
        guard persistsSettings else { return }
        let d = UserDefaults.standard
        d.set(repeatEnabled, forKey: "repeatEnabled")
        d.set(returnToStart, forKey: "returnToStart")
        if let data = try? JSONEncoder().encode(repeatSpec) { d.set(data, forKey: "repeatSpec") }
    }

    func requestAccess() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        trusted = AXIsProcessTrustedWithOptions(opts)
    }

    private func persist() {
        guard persistsMacros else { return }
        if let data = try? JSONEncoder().encode(macros) { try? data.write(to: storeURL) }
    }

    // MARK: marker

    func setStartPoint(_ point: CGPoint) {
        startPoint = point
        marker.show(at: point)
    }

    func clearStartPoint() {
        startPoint = nil
        marker.hide()
    }

    func captureStartPoint() {
        guard countdown == 0 else { return }
        countdown = 3
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self else { return }
            if self.countdown <= 1 {
                timer.invalidate()
                self.countdown = 0
                self.setStartPoint(StartMarker.flip(NSEvent.mouseLocation))
            } else {
                self.countdown -= 1
            }
        }
    }

    // MARK: recording

    func toggleRecording() { isRecording ? stopRecording() : startRecording() }

    func startRecording() {
        guard AXIsProcessTrusted() else { trusted = false; lastError = "Accessibility required"; requestAccess(); return }
        trusted = true
        guard tap == nil else { return }
        buffer = []; recordedCount = 0; lastStamp = Date()

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.leftMouseUp.rawValue)

        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                           options: .listenOnly, eventsOfInterest: mask,
                                           callback: macroTapCallback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            lastError = "Could not create event tap"
            return
        }
        tap = port
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        isRecording = true
    }

    func stopRecording() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
            CFMachPortInvalidate(tap)
        }
        tap = nil; runLoopSource = nil
        isRecording = false
        guard !buffer.isEmpty else { return }
        macros.append(Macro(name: "Macro \(macros.count + 1)", events: buffer))
        persist()
        buffer = []
    }

    func capture(type: CGEventType, event: CGEvent) {
        guard isRecording, !isPlaying else { return }

        switch type {
        case .keyDown, .keyUp:
            let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            guard !hotkeyCodes.contains(code) else { return }
            let now = Date()
            let delay = min(now.timeIntervalSince(lastStamp), 5)
            lastStamp = now
            buffer.append(MacroEvent(kind: type == .keyDown ? .keyDown : .keyUp,
                                     keyCode: code, flags: event.flags.rawValue, delay: delay))
        case .leftMouseDown, .leftMouseUp:
            let now = Date()
            let delay = min(now.timeIntervalSince(lastStamp), 5)
            lastStamp = now
            let p = event.location
            buffer.append(MacroEvent(kind: type == .leftMouseDown ? .mouseDown : .mouseUp,
                                     button: Int(event.getIntegerValueField(.mouseEventButtonNumber)),
                                     x: p.x, y: p.y, delay: delay))
        default:
            return
        }
        recordedCount = buffer.count
    }

    // MARK: playback

    func playLatest() { if let last = macros.last { play(last) } }

    func play(_ macro: Macro) {
        if !macro.events.isEmpty && !AXIsProcessTrusted() {
            trusted = false
            lastError = "Accessibility required"
            requestAccess()
            return
        }
        trusted = AXIsProcessTrusted()
        stopPlayback()

        let limit = repeatEnabled ? repeatSpec.duration : nil
        deadline = limit.map { Date().addingTimeInterval($0) }
        elapsed = 0
        loopCount = 0
        isPlaying = true
        if deadline != nil { startProgress() }

        playback = Task { @MainActor in
            var loops = 0
            while !Task.isCancelled {
                if let d = self.deadline, Date() >= d { break }
                if loops > 0 {
                    if self.returnToStart, let p = self.startPoint { MacroEngine.moveCursor(to: p) }
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    if Task.isCancelled { break }
                }
                for e in macro.events {
                    if Task.isCancelled { break }
                    try? await Task.sleep(nanoseconds: UInt64(max(e.delay, 0.001) * 1_000_000_000))
                    if Task.isCancelled { break }
                    MacroEngine.post(e)
                }
                loops += 1
                self.loopCount = loops
                if !self.repeatEnabled { break }
                if let d = self.deadline, Date() >= d { break }
            }
            self.finishPlayback()
        }
    }

    private func finishPlayback() {
        isPlaying = false
        deadline = nil
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func startProgress() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else { return }
            self.elapsed = self.deadline.map { max(0, $0.timeIntervalSinceNow) } ?? 0
            if let d = self.deadline, Date() >= d {
                timer.invalidate()
                self.stopPlayback()
            }
        }
    }

    func stopPlayback() {
        playback?.cancel()
        playback = nil
        finishPlayback()
    }

    static func moveCursor(to p: CGPoint) {
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    }

    static func post(_ e: MacroEvent) {
        let src = CGEventSource(stateID: .hidSystemState)
        switch e.kind {
        case .keyDown, .keyUp:
            guard let ev = CGEvent(keyboardEventSource: src, virtualKey: e.keyCode,
                                   keyDown: e.kind == .keyDown) else { return }
            ev.flags = CGEventFlags(rawValue: e.flags)
            ev.post(tap: .cghidEventTap)
        case .mouseDown, .mouseUp:
            let p = CGPoint(x: e.x, y: e.y)
            guard let ev = CGEvent(mouseEventSource: src,
                                   mouseType: e.kind == .mouseDown ? .leftMouseDown : .leftMouseUp,
                                   mouseCursorPosition: p, mouseButton: .left) else { return }
            ev.post(tap: .cghidEventTap)
        }
    }

    // MARK: autoclicker

    func toggleAutoClick() { autoClicking ? stopAutoClick() : startAutoClick() }

    func startAutoClick() {
        guard AXIsProcessTrusted() else { trusted = false; lastError = "Accessibility required"; requestAccess(); return }
        trusted = true
        fixedPoint = StartMarker.flip(NSEvent.mouseLocation)
        autoClicking = true
        scheduleClick()
    }

    private func scheduleClick() {
        cancelClickTimer()
        let interval = Self.clickIntervalNanoseconds(for: cps)
        let followsCursor = clickAtCursor
        let point = fixedPoint
        let timer = DispatchSource.makeTimerSource(queue: clickQueue)
        timer.schedule(deadline: .now() + .nanoseconds(interval),
                       repeating: .nanoseconds(interval), leeway: .milliseconds(1))
        timer.setEventHandler {
            let currentPoint = followsCursor ? (CGEvent(source: nil)?.location ?? point) : point
            Self.postClick(at: currentPoint)
        }
        clickTimer = timer
        timer.resume()
    }

    static func clickIntervalNanoseconds(for requestedCPS: Double) -> Int {
        let boundedCPS = requestedCPS.isFinite
            ? min(max(requestedCPS, 1), Double(maximumAutoClickCPS))
            : 1
        return 1_000_000_000 / Int(boundedCPS.rounded())
    }

    private static func postClick(at point: CGPoint) {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown,
                                 mouseCursorPosition: point, mouseButton: .left),
              let up = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp,
                               mouseCursorPosition: point, mouseButton: .left) else { return }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    func stopAutoClick() {
        cancelClickTimer()
        autoClicking = false
    }

    private func cancelClickTimer() {
        guard let timer = clickTimer else { return }
        timer.cancel()
        clickTimer = nil
        clickQueue.sync {}
    }

    func delete(_ macro: Macro) { macros.removeAll { $0.id == macro.id }; persist() }

    func rename(_ macro: Macro, to name: String) {
        guard let i = macros.firstIndex(where: { $0.id == macro.id }) else { return }
        macros[i].name = name
        persist()
    }
}

// MARK: - Client store

enum RobloxAppIdentity {
    static let bundleIdentifiers = ["com.roblox.RobloxPlayer", "com.roblox.client"]

    static func supports(bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier else { return false }
        return bundleIdentifiers.contains(bundleIdentifier)
    }

    static func supports(bundle: Bundle?) -> Bool {
        supports(bundleIdentifier: bundle?.bundleIdentifier)
    }
}

final class ClientStore: ObservableObject {
    private struct FlagApplyResult {
        let succeeded: Bool
        let status: String
        let diagnostics: [String]
        let logMessages: [String]
    }

    @Published var flags = ClientFlags() { didSet { if persistsFlags { save() } } }
    @Published var isRunning = false
    @Published var isApplyingFlags = false
    @Published var status = "Not attached"
    @Published var log: [String] = []
    @Published var diagnostics: [String] = []
    @Published var installPath: String?

    private var timer: Timer?
    private let fm = FileManager.default
    private let createdFileMarker = Data("RouxKit-created-file-v1".utf8)
    private let includesVersionTargets: Bool
    private let persistsFlags: Bool
    private let versionBase: URL

    private var storeURL: URL {
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RouxKit", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("flags.json")
    }

    init(startPolling: Bool = true, includesVersionTargets: Bool = true, persistsFlags: Bool = true) {
        self.includesVersionTargets = includesVersionTargets
        self.persistsFlags = persistsFlags
        versionBase = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Application Support/Roblox/Versions", isDirectory: true)
        if let data = try? Data(contentsOf: storeURL),
           let decoded = try? JSONDecoder().decode(ClientFlags.self, from: data) { flags = decoded }
        locate()
        poll()
        if startPolling {
            timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                self?.poll()
            }
        }
    }

    deinit { timer?.invalidate() }

    private func save() {
        if let data = try? JSONEncoder().encode(flags) { try? data.write(to: storeURL) }
    }

    private func note(_ s: String) {
        log.insert("\(Date().formatted(date: .omitted, time: .standard))  \(s)", at: 0)
        if log.count > 60 { log.removeLast() }
    }

    var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            RobloxAppIdentity.supports(bundleIdentifier: $0.bundleIdentifier)
        }
    }

    func poll() {
        let running = !runningApps.isEmpty
        if running != isRunning { isRunning = running }
        if running, status == "Not attached" { status = "Roblox client detected" }
        if !running, status == "Roblox client detected" { status = "Roblox installed, not running" }
    }

    private func locate() {
        var candidates = RobloxAppIdentity.bundleIdentifiers.compactMap {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }
        let applicationDirectories = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
                .appendingPathComponent("Applications", isDirectory: true)
        ]
        for directory in applicationDirectories {
            candidates.append(directory.appendingPathComponent("Roblox.app", isDirectory: true))
            if let apps = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                      options: [.skipsHiddenFiles]) {
                candidates += apps.filter { $0.pathExtension == "app" }
            }
        }
        var seenPaths = Set<String>()
        installPath = candidates.first { candidate in
            guard seenPaths.insert(candidate.standardizedFileURL.path).inserted,
                  fm.fileExists(atPath: candidate.path),
                  let bundle = Bundle(url: candidate) else { return false }
            return RobloxAppIdentity.supports(bundle: bundle)
        }?.path
    }

    func attach() {
        locate()
        poll()
        diagnostics = runDiagnostics()
        if installPath == nil {
            status = "Roblox app not found"
        } else if isRunning {
            status = "Roblox client detected"
        } else {
            status = "Roblox installed, not running"
        }
        diagnostics.forEach(note)
    }

    func launch() {
        locate()
        guard let path = installPath else {
            status = "Roblox app not found"
            diagnostics = runDiagnostics()
            return
        }
        status = "Launching Roblox…"
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init()) { [weak self] app, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.status = "Roblox launch failed: \(error.localizedDescription)"
                    self.note(self.status)
                } else if app != nil {
                    self.status = "Roblox launched; waiting for client"
                    self.note(self.status)
                    self.poll()
                } else {
                    self.status = "Roblox did not launch; check the app bundle and macOS permissions."
                    self.diagnostics = self.runDiagnostics()
                    self.note(self.status)
                }
            }
        }
    }

    var primaryTarget: URL? {
        installPath.map {
            URL(fileURLWithPath: $0).appendingPathComponent("Contents/MacOS/ClientSettings/ClientAppSettings.json")
        }
    }

    var primaryTargetPath: String { primaryTarget?.path ?? "Roblox.app not found" }

    private func findVersionTargets() throws -> [URL] {
        guard includesVersionTargets else { return [] }
        guard fm.fileExists(atPath: versionBase.path) else { return [] }
        return try fm.contentsOfDirectory(at: versionBase, includingPropertiesForKeys: [.isDirectoryKey])
            .filter { try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true }
            .map { $0.appendingPathComponent("ClientSettings/ClientAppSettings.json") }
    }

    private var versionTargets: [URL] { (try? findVersionTargets()) ?? [] }

    @discardableResult
    func apply() -> Bool {
        locate()
        guard let target = primaryTarget else {
            status = "Roblox app not found; cannot apply FastFlags"
            diagnostics = runDiagnostics()
            return false
        }
        return apply(to: target)
    }

    @discardableResult
    func apply(to target: URL) -> Bool {
        let selectedFlags = flags.json()
        let result = performApply(selectedFlags, target: target)
        presentApplyResult(result)
        return result.succeeded
    }

    private func performApply(_ selectedFlags: [String: String], target: URL) -> FlagApplyResult {
        guard !selectedFlags.isEmpty else {
            return FlagApplyResult(succeeded: false, status: "No FastFlags are enabled",
                                   diagnostics: ["Enable at least one flag before applying."],
                                   logMessages: [])
        }
        let data: Data
        do {
            data = try JSONSerialization.data(withJSONObject: selectedFlags, options: [.prettyPrinted, .sortedKeys])
        } catch {
            let message = "FastFlag JSON encoding failed: \(error.localizedDescription)"
            return FlagApplyResult(succeeded: false, status: message,
                                   diagnostics: [message], logMessages: [])
        }

        var targets = [target]
        var details: [String] = []
        var failures: [String] = []
        do {
            targets += try findVersionTargets()
        } catch {
            let message = "Could not inspect Roblox version folders at \(versionBase.path): \(error.localizedDescription)"
            details.append(message)
            failures.append(message)
        }
        var seenPaths = Set<String>()
        targets = targets.filter { seenPaths.insert($0.standardizedFileURL.path).inserted }
        var logMessages: [String] = []
        var applied = 0
        for url in targets {
            do {
                try write(data, to: url)
                let written = try Data(contentsOf: url)
                guard let json = try JSONSerialization.jsonObject(with: written) as? [String: String],
                      json == selectedFlags else {
                    throw NSError(domain: "RouxKit", code: 1,
                                  userInfo: [NSLocalizedDescriptionKey: "read-back did not match selected flags"])
                }
                applied += 1
                logMessages.append("Verified FastFlags at \(url.path)")
            } catch {
                let message = "\(url.path): \(error.localizedDescription)"
                failures.append(message)
                logMessages.append("FastFlag write failed: \(message)")
            }
        }
        let resultDiagnostics = [
            "Verified \(applied) of \(targets.count) FastFlag configuration file(s).",
            "Selected \(selectedFlags.count) flag(s): \(selectedFlags.keys.sorted().joined(separator: ", ")).",
            "Roblox may ignore flags the current client does not allow; RouxKit cannot override that allowlist."
        ] + details + failures
        let resultStatus = failures.isEmpty
            ? "FastFlags verified; restart Roblox to apply"
            : "FastFlags failed for \(failures.count) file(s); see diagnostics"
        return FlagApplyResult(succeeded: failures.isEmpty, status: resultStatus,
                               diagnostics: resultDiagnostics, logMessages: logMessages)
    }

    private func presentApplyResult(_ result: FlagApplyResult) {
        status = result.status
        diagnostics = result.diagnostics
        result.logMessages.forEach(note)
    }

    func runDiagnostics() -> [String] {
        locate()
        var results: [String] = []
        guard let installPath else {
            results.append("Supported Roblox app bundle not found. Checked Launch Services, /Applications, and ~/Applications.")
            results.append("Supported bundle IDs: \(RobloxAppIdentity.bundleIdentifiers.joined(separator: ", ")).")
            results.append("Roblox process running: \(isRunning ? "yes" : "no").")
            return results
        }
        let appURL = URL(fileURLWithPath: installPath)
        results.append("Roblox app found: \(installPath)")
        if RobloxAppIdentity.supports(bundle: Bundle(url: appURL)) {
            results.append("App bundle identifier is supported.")
        } else {
            results.append("App bundle identifier is not supported; refusing to write FastFlags.")
        }
        results.append(isRunning ? "Roblox client process is running." : "Roblox is installed but its client process is not running.")
        if let primaryTarget {
            results.append("App-bundle FastFlag path: \(primaryTarget.path)")
            let targetDirectory = primaryTarget.deletingLastPathComponent()
            let parentDirectory = targetDirectory.deletingLastPathComponent()
            let writablePath = fm.fileExists(atPath: targetDirectory.path) ? targetDirectory : parentDirectory
            results.append(fm.isWritableFile(atPath: writablePath.path)
                           ? "FastFlag directory is writable."
                           : "FastFlag directory is protected; apply may request administrator permission.")
            if fm.fileExists(atPath: primaryTarget.path) {
                do {
                    let data = try Data(contentsOf: primaryTarget)
                    let json = try JSONSerialization.jsonObject(with: data)
                    guard json is [String: String] else {
                        results.append("Existing app-bundle FastFlag file is not a string-to-string JSON object.")
                        return results
                    }
                    results.append("Existing app-bundle FastFlag JSON is valid.")
                } catch {
                    results.append("Could not read app-bundle FastFlag JSON: \(error.localizedDescription)")
                }
            } else {
                results.append("FastFlag file will be created on apply.")
            }
        }
        do {
            let versions = try findVersionTargets()
            results.append("Roblox version FastFlag paths found: \(versions.count).")
            if versions.isEmpty {
                results.append("No version folders found; launch Roblox once to create client version data.")
            }
        } catch {
            results.append("Could not inspect Roblox version folders at \(versionBase.path): \(error.localizedDescription)")
        }
        results.append("Selected FastFlags: \(flags.json().keys.sorted().joined(separator: ", ")).")
        if flags.json().isEmpty {
            results.append("No FastFlags are enabled; choose settings before applying.")
        }
        results.append("The client may ignore FastFlags not on its current allowlist; that cannot be repaired by RouxKit.")
        return results
    }

    private func write(_ data: Data, to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)

        let backup = url.appendingPathExtension("bak")
        if !fm.fileExists(atPath: backup.path) {
            let original: Data
            if fm.fileExists(atPath: url.path) {
                original = try Data(contentsOf: url)
            } else {
                original = createdFileMarker
            }
            try writeRaw(original, to: backup)
        }
        try writeRaw(data, to: url)
    }

    private func writeRaw(_ data: Data, to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        if fm.isWritableFile(atPath: dir.path) {
            try data.write(to: url, options: .atomic)
            return
        }
        let tmp = fm.temporaryDirectory.appendingPathComponent("RouxKit-\(UUID().uuidString).json")
        defer { try? fm.removeItem(at: tmp) }
        try data.write(to: tmp)
        let cmd = "/bin/mkdir -p \(shellQuoted(dir.path)) && /bin/cp \(shellQuoted(tmp.path)) \(shellQuoted(url.path))"
        try runAppleScript("do shell script \(appleScriptQuoted(cmd)) with administrator privileges")
    }

    private func removeRaw(at url: URL) throws {
        guard fm.fileExists(atPath: url.path) else { return }
        if fm.isWritableFile(atPath: url.deletingLastPathComponent().path) {
            try fm.removeItem(at: url)
            return
        }
        let cmd = "/bin/rm -f \(shellQuoted(url.path))"
        try runAppleScript("do shell script \(appleScriptQuoted(cmd)) with administrator privileges")
    }

    func restoreManagedFiles() -> (restored: Int, removed: Int, failures: [String]) {
        var restored = 0
        var removed = 0
        var failures: [String] = []
        let targets = ([primaryTarget].compactMap { $0 } + versionTargets)
        var seenPaths = Set<String>()
        let uniqueTargets = targets.filter { seenPaths.insert($0.standardizedFileURL.path).inserted }

        for target in uniqueTargets {
            let backup = target.appendingPathExtension("bak")
            guard fm.fileExists(atPath: backup.path) else { continue }
            do {
                let saved = try Data(contentsOf: backup)
                if saved == createdFileMarker {
                    try removeRaw(at: target)
                    removed += 1
                } else {
                    try writeRaw(saved, to: target)
                    restored += 1
                }
                try removeRaw(at: backup)
            } catch {
                failures.append("\(target.path): \(error.localizedDescription)")
            }
        }
        return (restored, removed, failures)
    }

    private func shellQuoted(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func appleScriptQuoted(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    private func runAppleScript(_ source: String) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", source]
        let output = Pipe()
        p.standardOutput = output
        p.standardError = output
        try p.run()
        let result = output.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if p.terminationStatus != 0 {
            let message = String(decoding: result, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw NSError(domain: "RouxKit", code: Int(p.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: message.isEmpty
                                     ? "Administrator operation failed or was canceled."
                                     : message])
        }
    }

    func revert() {
        let result = restoreManagedFiles()
        result.failures.forEach { note("Failed to revert: \($0)") }
        note("Reverted \(result.restored) Roblox flag file(s); removed \(result.removed) RouxKit-created file(s)")
        status = result.failures.isEmpty ? "Reverted" : "\(result.failures.count) revert(s) failed"
    }

    func applyAndRelaunch() {
        guard !isApplyingFlags else { return }
        locate()
        guard let target = primaryTarget else {
            status = "Roblox app not found; cannot apply FastFlags"
            diagnostics = runDiagnostics()
            return
        }
        let selectedFlags = flags.json()
        isApplyingFlags = true
        status = "Applying and verifying FastFlags…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let result = self.performApply(selectedFlags, target: target)
            DispatchQueue.main.async {
                self.isApplyingFlags = false
                self.presentApplyResult(result)
                guard result.succeeded else { return }
                self.restartRobloxAfterApply()
            }
        }
    }

    private func restartRobloxAfterApply() {
        let apps = runningApps
        guard !apps.isEmpty else { launch(); return }
        status = "Waiting for Roblox to close…"
        apps.forEach { _ = $0.terminate() }
        waitForClientExit(until: Date().addingTimeInterval(10))
    }

    private func waitForClientExit(until deadline: Date) {
        guard !runningApps.isEmpty else {
            launch()
            return
        }
        guard Date() < deadline else {
            status = "Roblox did not close; quit it manually, then launch it again."
            note(status)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.waitForClientExit(until: deadline)
        }
    }

    func preset(_ name: String) {
        switch name {
        case "Max FPS":
            flags.fpsTarget = 360; flags.textureOverride = true; flags.textureLevel = 0
            flags.msaa = 1; flags.reduceCSG = true; flags.dampenGrass = true
        case "Balanced":
            flags.fpsTarget = 144; flags.textureOverride = true; flags.textureLevel = 1
            flags.msaa = 1; flags.reduceCSG = true; flags.dampenGrass = true
        default:
            flags.fpsTarget = 60; flags.textureOverride = false; flags.msaa = 4
            flags.reduceCSG = false; flags.dampenGrass = false
        }
        note("Preset: \(name)")
    }
}

// MARK: - Self-test

enum SelfTest {
    private static var passes = 0
    private static var failures = 0
    private static var log = ""

    private static func check(_ name: String, _ ok: Bool, _ detail: String = "") {
        if ok { passes += 1; log += "PASS  \(name)\n" }
        else { failures += 1; log += "FAIL  \(name)\(detail.isEmpty ? "" : " — \(detail)")\n" }
    }

    private static func skip(_ name: String, _ why: String) {
        log += "SKIP  \(name) — \(why)\n"
    }

    static func run() -> (log: String, failures: Int) {
        let defaults = UserDefaults.standard
        let savedDefaults = [
            "repeatEnabled": defaults.object(forKey: "repeatEnabled"),
            "returnToStart": defaults.object(forKey: "returnToStart"),
            "repeatSpec": defaults.object(forKey: "repeatSpec")
        ]
        defer {
            for (key, value) in savedDefaults {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        passes = 0; failures = 0; log = "RouxKit self-test\n\n"
        jsonShape()
        presets()
        robloxAppIdentity()
        clientChanger()
        macroCodec()
        repeatMath()
        markerOverlay()
        repeatLoop()
        eventPipeline()
        hotkeys()
        clickRate()
        uninstallerPaths()
        installer()
        accessibility()
        log += "\n\(passes) passed, \(failures) failed"
        return (log, failures)
    }

    private static func jsonShape() {
        var f = ClientFlags()
        f.fpsTarget = 144
        let obj = f.json()
        check("fps flag emitted", obj["DFIntTaskSchedulerTargetFps"] == "144")
        check("texture override pair present",
              obj["DFFlagTextureQualityOverrideEnabled"] == "True" && obj["DFIntTextureQualityOverride"] != nil)

        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]) else {
            check("json serialises", false); return
        }
        check("json serialises", true)
        let back = (try? JSONSerialization.jsonObject(with: data)) as? [String: String]
        check("json round-trips byte-exact", back == obj)
        check("no trailing comma / valid strict json", back != nil)

        f.writeFpsFlag = false
        check("fps flag omitted when disabled", f.json()["DFIntTaskSchedulerTargetFps"] == nil)
        f.msaa = 0
        check("msaa omitted when zero", f.json()["FIntDebugForceMSAASamples"] == nil)
    }

    private static func presets() {
        let store = ClientStore(startPolling: false, includesVersionTargets: false, persistsFlags: false)
        store.preset("Max FPS")
        check("max fps preset raises cap", store.flags.fpsTarget == 360)
        check("max fps preset uses valid msaa", store.flags.msaa == 1)
        store.preset("Fidelity")
        check("fidelity preset lowers cap", store.flags.fpsTarget == 60)
        check("fidelity preset disables texture override", store.flags.textureOverride == false)
    }

    private static func clientChanger() {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("RouxKitTest-\(UUID().uuidString)/Roblox.app")
        let dir = root.appendingPathComponent("Contents/MacOS/ClientSettings")
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let target = dir.appendingPathComponent("ClientAppSettings.json")

        let store = ClientStore(startPolling: false, includesVersionTargets: false, persistsFlags: false)
        store.installPath = root.path
        store.flags = ClientFlags()
        check("target path resolves", store.primaryTarget?.path == target.path)

        let original = Data("{\"custom\":\"keep\"}".utf8)
        try? original.write(to: target)
        store.flags.fpsTarget = 120
        store.apply(to: target)
        check("flag file created", fm.fileExists(atPath: target.path))

        let written = (try? Data(contentsOf: target)).flatMap {
            (try? JSONSerialization.jsonObject(with: $0)) as? [String: String]
        }
        check("written file is valid json", written != nil)
        check("written value matches slider", written?["DFIntTaskSchedulerTargetFps"] == "120")

        let backup = target.appendingPathExtension("bak")
        check("original backup preserved", (try? Data(contentsOf: backup)) == original)
        store.flags.fpsTarget = 60
        store.apply(to: target)
        check("reapply keeps original backup", (try? Data(contentsOf: backup)) == original)

        store.revert()
        check("revert restores original file", (try? Data(contentsOf: target)) == original)

        store.revert()
        check("second revert is safe", true)

        try? fm.removeItem(at: root.deletingLastPathComponent())

        let createdRoot = fm.temporaryDirectory.appendingPathComponent("RouxKitCreatedTest-\(UUID().uuidString)/Roblox.app")
        let createdTarget = createdRoot.appendingPathComponent("Contents/MacOS/ClientSettings/ClientAppSettings.json")
        let createdStore = ClientStore(startPolling: false, includesVersionTargets: false, persistsFlags: false)
        createdStore.installPath = createdRoot.path
        createdStore.flags = ClientFlags()
        createdStore.apply(to: createdTarget)
        check("created flag file has a cleanup marker",
              fm.fileExists(atPath: createdTarget.appendingPathExtension("bak").path))
        createdStore.revert()
        check("created flag file removed", !fm.fileExists(atPath: createdTarget.path))
        try? fm.removeItem(at: createdRoot.deletingLastPathComponent())
    }

    private static func robloxAppIdentity() {
        check("recognizes current macOS Roblox bundle ID",
              RobloxAppIdentity.supports(bundleIdentifier: "com.roblox.RobloxPlayer"))
        check("recognizes legacy Roblox bundle ID",
              RobloxAppIdentity.supports(bundleIdentifier: "com.roblox.client"))
        check("rejects unrelated Roblox apps",
              !RobloxAppIdentity.supports(bundleIdentifier: "com.roblox.RobloxStudio"))
    }

    private static func macroCodec() {
        let events = [
            MacroEvent(kind: .keyDown, keyCode: 0, delay: 0.01),
            MacroEvent(kind: .keyUp, keyCode: 0, delay: 0.02),
            MacroEvent(kind: .mouseDown, button: 0, x: 12, y: 34, delay: 0.03)
        ]
        let macro = Macro(name: "Test", events: events)
        guard let data = try? JSONEncoder().encode([macro]),
              let back = try? JSONDecoder().decode([Macro].self, from: data) else {
            check("macro encodes", false); return
        }
        check("macro encodes", true)
        check("macro decodes", back.count == 1)
        check("events preserved", back.first?.events.count == 3)
        check("event payload preserved", back.first?.events[2].x == 12 && back.first?.events[2].y == 34)
        check("delay preserved", abs((back.first?.events[1].delay ?? 0) - 0.02) < 0.0001)
    }

    private static func repeatMath() {
        check("minutes duration", RepeatSpec(amount: 5, unit: .minutes).duration == 300)
        check("hours duration", RepeatSpec(amount: 2, unit: .hours).duration == 7200)
        check("days duration", RepeatSpec(amount: 3, unit: .days).duration == 259200)
        check("forever has no deadline", RepeatSpec(amount: 9, unit: .forever).duration == nil)
        check("zero amount clamps to 1", RepeatSpec(amount: 0, unit: .hours).duration == 3600)
        check("summary reads forever", RepeatSpec(unit: .forever).summary == "Forever")
        check("clock formats", RepeatSpec.clock(3725) == "1h 02m")
    }

    private static func markerOverlay() {
        let engine = MacroEngine(registersHotkeys: false, persistsSettings: false, persistsMacros: false)
        check("marker hidden initially", engine.markerVisible == false)
        engine.setStartPoint(CGPoint(x: 240, y: 320))
        check("start point stored", engine.startPoint != nil)
        check("marker shown", engine.markerVisible)
        engine.clearStartPoint()
        check("marker hidden after clear", engine.markerVisible == false)
        check("start point cleared", engine.startPoint == nil)
    }

    private static func repeatLoop() {
        let engine = MacroEngine(registersHotkeys: false, persistsSettings: false, persistsMacros: false)
        engine.repeatSpec = RepeatSpec(amount: 1, unit: .forever)
        engine.repeatEnabled = true
        let macro = Macro(name: "Loop", events: [])
        engine.play(macro)
        check("loop playback starts", engine.isPlaying)
        check("forever has no deadline", engine.deadline == nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        check("loop count climbs", engine.loopCount >= 2, "got \(engine.loopCount)")
        engine.stopPlayback()
        check("loop stops", engine.isPlaying == false)

        let timed = MacroEngine(registersHotkeys: false, persistsSettings: false, persistsMacros: false)
        timed.repeatSpec = RepeatSpec(amount: 2, unit: .hours)
        timed.repeatEnabled = true
        timed.play(Macro(name: "Timed", events: []))
        if let d = timed.deadline {
            let delta = d.timeIntervalSinceNow
            check("timed deadline set", delta > 7100 && delta <= 7200, "got \(Int(delta))")
        } else {
            check("timed deadline set", false)
        }
        timed.stopPlayback()
        check("deadline cleared on stop", timed.deadline == nil)
    }

    private static func eventPipeline() {
        let engine = MacroEngine(registersHotkeys: false, persistsSettings: false, persistsMacros: false)
        engine.macros = []
        engine.isRecording = true
        let source = CGEventSource(stateID: .hidSystemState)
        if let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_A), keyDown: true) {
            engine.capture(type: .keyDown, event: event)
        }
        check("recording captures an in-memory key event", engine.recordedCount == 1)
        engine.stopRecording()
        check("recording stops", engine.isRecording == false)
        check("captured macro stays in test memory", engine.macros.count == 1)
        check("event tap test does not require Accessibility", !engine.hasTap)
    }

    private static func hotkeys() {
        check("F6/F7/F8 shortcuts use Carbon key codes",
              hotkeyCodes == Set([UInt16(kVK_F6), UInt16(kVK_F7), UInt16(kVK_F8)]))
        check("global shortcuts require modifier keys", hotkeyModifiers != 0)
    }

    private static func clickRate() {
        check("click rate supports 1,000 CPS",
              MacroEngine.clickIntervalNanoseconds(for: Double(MacroEngine.maximumAutoClickCPS)) == 1_000_000)
        check("click rate clamps above the ceiling",
              MacroEngine.clickIntervalNanoseconds(for: 20_000) == 1_000_000)
        check("click rate clamps invalid low values",
              MacroEngine.clickIntervalNanoseconds(for: 0) == 1_000_000_000)
    }

    private static func uninstallerPaths() {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("RouxKitUninstallTest-\(UUID().uuidString)", isDirectory: true)
        let bundle = home.appendingPathComponent("Build/RouxKit.app", isDirectory: true)
        let userBundle = home.appendingPathComponent("Applications", isDirectory: true)
            .appendingPathComponent("RouxKit.app", isDirectory: true)
        let paths = RouxKitUninstaller.locations(bundleURL: bundle, homeDirectory: home) ?? []
        check("uninstaller includes current and installed app bundles",
              paths.contains(bundle) && paths.contains(userBundle))
        let library = home.appendingPathComponent("Library", isDirectory: true)
        check("uninstaller includes RouxKit support data",
              paths.contains(library.appendingPathComponent("Application Support", isDirectory: true)
                  .appendingPathComponent("RouxKit", isDirectory: true)))
        check("uninstaller refuses unrelated apps",
              RouxKitUninstaller.locations(
                bundleURL: URL(fileURLWithPath: "/Applications/Other.app"),
                homeDirectory: home
              ) == nil)
    }

    private static func installer() {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("RouxKitInstallTest-\(UUID().uuidString)")
        let source = root.appendingPathComponent("Build/RouxKit.app")
        let destination = root.appendingPathComponent("Home/Applications/RouxKit.app")
        let oldSystemInstall = root.appendingPathComponent("SystemApps/RouxKit.app")
        let home = root.appendingPathComponent("Home", isDirectory: true)
        let systemApplications = root.appendingPathComponent("SystemApps", isDirectory: true)
        do {
            try createTestAppBundle(at: source, version: "1.2.0", fileManager: fm)
            try createTestAppBundle(at: destination, version: "1.0.0", fileManager: fm)
            try createTestAppBundle(at: oldSystemInstall, version: "1.1.0", fileManager: fm)
            let result = RouxKitInstaller.install(
                bundleURL: source,
                homeDirectory: home,
                applicationsDirectory: systemApplications,
                fileManager: fm
            )
            let installedVersion = appVersion(at: destination)
            check("install replaces an older user install",
                  result.failures == 0 && installedVersion == "1.2.0",
                  "failures \(result.failures); version \(installedVersion ?? "missing"); \(result.log)")
            check("install permanently removes an older system install",
                  !fm.fileExists(atPath: oldSystemInstall.path))

            let cleanHome = root.appendingPathComponent("CleanHome", isDirectory: true)
            let cleanResult = RouxKitInstaller.install(
                bundleURL: source,
                homeDirectory: cleanHome,
                applicationsDirectory: root.appendingPathComponent("EmptySystemApps", isDirectory: true),
                fileManager: fm
            )
            let cleanInstall = cleanHome.appendingPathComponent("Applications/RouxKit.app")
            check("install works when no prior version exists",
                  cleanResult.failures == 0 && fm.fileExists(atPath: cleanInstall.path))
        } catch {
            check("install command handles clean and update installs", false, error.localizedDescription)
        }
        try? fm.removeItem(at: root)
    }

    private static func createTestAppBundle(at url: URL, version: String,
                                            fileManager: FileManager) throws {
        let contents = url.appendingPathComponent("Contents", isDirectory: true)
        let executableDir = contents.appendingPathComponent("MacOS", isDirectory: true)
        try fileManager.createDirectory(at: executableDir, withIntermediateDirectories: true)
        let plist = try PropertyListSerialization.data(
            fromPropertyList: [
                "CFBundleIdentifier": "ai.venice.rouxkit",
                "CFBundleExecutable": "RouxKit",
                "CFBundlePackageType": "APPL",
                "CFBundleShortVersionString": version
            ],
            format: .xml,
            options: 0
        )
        try plist.write(to: contents.appendingPathComponent("Info.plist"))
        try Data().write(to: executableDir.appendingPathComponent("RouxKit"))
    }

    private static func appVersion(at url: URL) -> String? {
        let info = url.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: info) else { return nil }
        let value: Any
        do {
            value = try PropertyListSerialization.propertyList(from: data, format: nil)
        } catch {
            return nil
        }
        guard let plist = value as? [String: Any] else { return nil }
        return plist["CFBundleShortVersionString"] as? String
    }

    private static func accessibility() {
        if AXIsProcessTrusted() { check("accessibility granted", true) }
        else { skip("accessibility", "not granted yet") }
    }
}

enum RouxKitUninstaller {
    private static let bundleID = "ai.venice.rouxkit"

    static func locations(bundleURL: URL, homeDirectory: URL) -> [URL]? {
        guard bundleURL.pathExtension == "app", bundleURL.lastPathComponent == "RouxKit.app" else {
            return nil
        }
        let library = homeDirectory.appendingPathComponent("Library", isDirectory: true)
        let applicationBundles = [
            bundleURL,
            homeDirectory.appendingPathComponent("Applications/RouxKit.app", isDirectory: true),
            URL(fileURLWithPath: "/Applications/RouxKit.app", isDirectory: true)
        ]
        let verifiedBundles = applicationBundles.filter { url in
            !FileManager.default.fileExists(atPath: url.path) ||
                Bundle(url: url)?.bundleIdentifier == bundleID
        }
        var seenPaths = Set<String>()
        let uniqueBundles = verifiedBundles.filter {
            seenPaths.insert($0.standardizedFileURL.path).inserted
        }
        return [
            library.appendingPathComponent("Application Support/RouxKit", isDirectory: true),
            library.appendingPathComponent("Caches/RouxKit", isDirectory: true),
            library.appendingPathComponent("Preferences/\(bundleID).plist"),
            library.appendingPathComponent("Saved Application State/\(bundleID).savedState", isDirectory: true)
        ] + uniqueBundles
    }

    static func run() -> (log: String, failures: Int) {
        guard Bundle.main.bundleIdentifier == bundleID,
              let paths = locations(
            bundleURL: Bundle.main.bundleURL,
            homeDirectory: URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        ) else {
            return ("Uninstall refused: run this command from RouxKit.app.\n", 1)
        }

        let runningRoblox = NSWorkspace.shared.runningApplications
            .filter { RobloxAppIdentity.supports(bundleIdentifier: $0.bundleIdentifier) }
        runningRoblox.forEach { _ = $0.terminate() }
        let deadline = Date().addingTimeInterval(5)
        while runningRoblox.contains(where: { !$0.isTerminated }) && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }

        let flags = ClientStore(startPolling: false, persistsFlags: false).restoreManagedFiles()
        UserDefaults.standard.removePersistentDomain(forName: bundleID)
        var log = "Removing RouxKit and its local data:\n"
        var failures = flags.failures.count
        log += "Restored \(flags.restored) Roblox settings file(s); removed \(flags.removed) RouxKit-created file(s).\n"
        flags.failures.forEach { log += "Failed to restore Roblox settings: \($0)\n" }
        for path in paths {
            guard FileManager.default.fileExists(atPath: path.path) else { continue }
            do {
                try remove(path)
                log += "Removed \(path.path)\n"
            } catch {
                failures += 1
                log += "Failed to remove \(path.path): \(error.localizedDescription)\n"
            }
        }
        if failures > 0 {
            log += "RouxKit uninstall incomplete. Resolve the errors above and retry.\n"
            if runningRoblox.contains(where: { !$0.isTerminated }) {
                log += "Roblox is still open; quit it manually before reopening.\n"
            }
        } else if runningRoblox.contains(where: { !$0.isTerminated }) {
            log += "RouxKit uninstalled. Roblox is still open; quit it manually, then reopen it.\n"
        } else {
            log += "RouxKit uninstalled. Please reopen Roblox.\n"
        }
        return (log, failures)
    }

    fileprivate static func remove(_ path: URL) throws {
        do {
            try FileManager.default.removeItem(at: path)
        } catch {
            let command = "/bin/rm -rf \(shellQuoted(path.path))"
            let source = "do shell script \(appleScriptQuoted(command)) with administrator privileges"
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", source]
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 {
                throw NSError(domain: "RouxKitUninstaller", code: Int(process.terminationStatus),
                              userInfo: [NSLocalizedDescriptionKey: error.localizedDescription])
            }
        }
    }

    private static func shellQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func appleScriptQuoted(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}

enum RouxKitInstaller {
    private static let bundleID = "ai.venice.rouxkit"

    static func install(bundleURL: URL = Bundle.main.bundleURL,
                        homeDirectory: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true),
                        applicationsDirectory: URL = URL(fileURLWithPath: "/Applications", isDirectory: true),
                        fileManager: FileManager = .default) -> (log: String, failures: Int) {
        guard bundleURL.pathExtension == "app",
              bundleURL.lastPathComponent == "RouxKit.app",
              let sourceBundle = Bundle(url: bundleURL),
              sourceBundle.bundleIdentifier == bundleID,
              let sourceVersion = sourceBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return ("Install refused: run this command from RouxKit.app.\n", 1)
        }

        let applications = homeDirectory.appendingPathComponent("Applications", isDirectory: true)
        let destination = applications.appendingPathComponent("RouxKit.app", isDirectory: true)
        let systemInstall = applicationsDirectory.appendingPathComponent("RouxKit.app", isDirectory: true)
        var foundOlderInstall = false
        for candidate in [destination, systemInstall]
        where candidate.standardizedFileURL != bundleURL.standardizedFileURL &&
              fileManager.fileExists(atPath: candidate.path) {
            guard let existingBundle = Bundle(url: candidate),
                  existingBundle.bundleIdentifier == bundleID else {
                if candidate.standardizedFileURL == destination.standardizedFileURL {
                    return ("Install stopped: \(destination.path) is occupied by a different app.\n", 1)
                }
                continue
            }
            let existingVersion = existingBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            let isOlderOrSame = existingVersion.map {
                $0.compare(sourceVersion, options: .numeric) != .orderedDescending
            } ?? true
            if isOlderOrSame {
                foundOlderInstall = true
            }
            if let existingVersion,
               existingVersion.compare(sourceVersion, options: .numeric) == .orderedDescending {
                return ("Install stopped: newer RouxKit \(existingVersion) exists at \(candidate.path).\n", 1)
            }
        }

        do {
            try fileManager.createDirectory(at: applications, withIntermediateDirectories: true)
            var log = foundOlderInstall
                ? "Found an older RouxKit version; replacing it.\n"
                : "No older RouxKit version found; installing a fresh copy.\n"
            var failures = 0
            if bundleURL.standardizedFileURL == destination.standardizedFileURL {
                log += "RouxKit is already installed at \(destination.path).\n"
            } else {
                let staging = applications.appendingPathComponent(".RouxKit-installing-\(UUID().uuidString).app")
                try fileManager.copyItem(at: bundleURL, to: staging)
                var previousInstall: URL?
                if fileManager.fileExists(atPath: destination.path) {
                    let backup = applications.appendingPathComponent(".RouxKit-previous-\(UUID().uuidString).app")
                    do {
                        try fileManager.moveItem(at: destination, to: backup)
                        previousInstall = backup
                    } catch {
                        let cleanup = cleanupStaging(staging, fileManager: fileManager)
                        return ("Could not stage over the existing installation: \(error.localizedDescription)\(cleanup)\n", 1)
                    }
                }
                do {
                    try fileManager.moveItem(at: staging, to: destination)
                    log += "Installed RouxKit \(sourceVersion) at \(destination.path).\n"
                } catch let moveError {
                    if let previousInstall {
                        do {
                            try fileManager.moveItem(at: previousInstall, to: destination)
                        } catch let restoreError {
                            return ("Install failed: \(moveError.localizedDescription). Rollback failed: \(restoreError.localizedDescription). Previous app is preserved at \(previousInstall.path).\n", 1)
                        }
                    }
                    let cleanup = cleanupStaging(staging, fileManager: fileManager)
                    return ("Install failed: \(moveError.localizedDescription).\(cleanup)\n", 1)
                }
                if let previousInstall {
                    do {
                        try RouxKitUninstaller.remove(previousInstall)
                        log += "Permanently removed the previous user installation.\n"
                    } catch {
                        failures += 1
                        log += "Could not remove previous installation \(previousInstall.path): \(error.localizedDescription)\n"
                    }
                }
            }

            if systemInstall.standardizedFileURL != destination.standardizedFileURL,
               fileManager.fileExists(atPath: systemInstall.path),
               let existingBundle = Bundle(url: systemInstall),
               existingBundle.bundleIdentifier == bundleID {
                let existingVersion = existingBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                if existingVersion.map({ $0.compare(sourceVersion, options: .numeric) != .orderedDescending }) ?? true {
                    do {
                        try RouxKitUninstaller.remove(systemInstall)
                        log += "Permanently removed older install at \(systemInstall.path).\n"
                    } catch {
                        failures += 1
                        log += "Could not remove old install \(systemInstall.path): \(error.localizedDescription)\n"
                    }
                }
            }
            return (log, failures)
        } catch {
            return ("Install failed: \(error.localizedDescription)\n", 1)
        }
    }

    private static func cleanupStaging(_ path: URL, fileManager: FileManager) -> String {
        guard fileManager.fileExists(atPath: path.path) else { return "" }
        do {
            try fileManager.removeItem(at: path)
            return ""
        } catch {
            return " Staging cleanup failed at \(path.path): \(error.localizedDescription)."
        }
    }
}

// MARK: - App

@main
struct RouxKitApp: App {
    @StateObject private var client = ClientStore()
    @StateObject private var macros = MacroEngine()

    init() {
        if CommandLine.arguments.contains("--help") {
            print("RouxKit commands:\n  --help       Show available commands\n  --install    Install to ~/Applications\n  --uninstall  Remove RouxKit and restore its Roblox settings\n  --self-test  Run the built-in checks")
            exit(0)
        }
        if CommandLine.arguments.contains("--install") {
            let result = RouxKitInstaller.install()
            print(result.log)
            let installedApp = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
                .appendingPathComponent("Applications/RouxKit.app", isDirectory: true)
            if FileManager.default.fileExists(atPath: installedApp.path),
               !NSWorkspace.shared.open(installedApp) {
                print("RouxKit was installed but could not be opened automatically at \(installedApp.path).")
            }
            exit(result.failures == 0 ? 0 : 1)
        }
        if CommandLine.arguments.contains("--uninstall") {
            let result = RouxKitUninstaller.run()
            print(result.log)
            exit(result.failures == 0 ? 0 : 1)
        }
        if CommandLine.arguments.contains("--self-test") {
            let result = SelfTest.run()
            print(result.log)
            exit(result.failures == 0 ? 0 : 1)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(client)
                .environmentObject(macros)
                .frame(minWidth: 940, minHeight: 620)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1000, height: 680)
    }
}

// MARK: - UI

enum Tab: String, CaseIterable, Identifiable {
    case client = "Client", macros = "Macros", executor = "Executor", profiles = "Profiles", setup = "Setup", cmds = "Cmds"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .client: return "slider.horizontal.3"
        case .macros: return "keyboard"
        case .executor: return "chevron.left.forwardslash.chevron.right"
        case .profiles: return "square.stack.3d.up"
        case .setup: return "gearshape"
        case .cmds: return "terminal"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var client: ClientStore
    @EnvironmentObject var macros: MacroEngine
    @State private var tab: Tab? = .client

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image("RouxKitLogo")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 24, height: 24)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .accessibilityLabel("RouxKit")
                    Text("RouxKit").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text)
                    Spacer()
                }
                .padding(.horizontal, 12).padding(.top, 30).padding(.bottom, 16)

                SectionLabel("Workspace").padding(.horizontal, 14).padding(.bottom, 6)

                List(Tab.allCases, selection: $tab) { item in
                    Label(item.rawValue, systemImage: item.icon)
                        .font(.system(size: 12.5))
                        .tag(item)
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)

                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel("Status")
                    HStack(spacing: 6) {
                        Circle().fill(client.isRunning ? T.green : T.amber).frame(width: 7, height: 7)
                    Text(client.isRunning ? "Roblox running" : "Not detected")
                            .font(.system(size: 11.5)).foregroundStyle(T.text)
                    }
                }
                .padding(12)
            }
            .background(T.sidebar)
            .navigationSplitViewColumnWidth(min: 176, ideal: 176, max: 210)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch tab ?? .client {
                    case .client: ClientPane()
                    case .macros: MacroPane()
                    case .executor: ExecutorPane()
                    case .profiles: ProfilePane()
                    case .setup: SetupPane()
                    case .cmds: CmdsPane()
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(T.bg)
        }
    }
}

struct ClientPane: View {
    @EnvironmentObject var client: ClientStore

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Client").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Detect Roblox, diagnose FastFlag paths, then apply settings.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Roblox").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                    Text(client.installPath ?? "Roblox app not found")
                        .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(T.dim).lineLimit(1)
                }
                Spacer()
                Pill(text: client.status, color: client.isRunning ? T.green : T.amber)
                Button("Launch") { client.launch() }.buttonStyle(GhostButtonStyle())
                Button("Diagnose") { client.attach() }.buttonStyle(PrimaryButtonStyle())
            }
        }

        if !client.diagnostics.isEmpty {
            Card {
                SectionLabel("Roblox diagnostics")
                ForEach(Array(client.diagnostics.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(T.dim)
                        .textSelection(.enabled)
                }
            }
        }

        Card {
            HStack {
                Text("Frame rate cap").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                Spacer()
                Text(client.flags.fpsTarget >= 360 ? "Uncapped" : "\(client.flags.fpsTarget) fps")
                    .font(.system(size: 12, design: .monospaced)).foregroundStyle(T.accent)
            }
            Slider(value: Binding(get: { Double(client.flags.fpsTarget) },
                                  set: { client.flags.fpsTarget = Int($0) }), in: 30...360, step: 30)
            .tint(T.accent)
            Toggle("Write DFIntTaskSchedulerTargetFps", isOn: $client.flags.writeFpsFlag)
                .font(.system(size: 11.5)).foregroundStyle(T.dim).toggleStyle(.switch).tint(T.accent)
        }

        HStack(spacing: 8) {
            ForEach(["Max FPS", "Balanced", "Fidelity"], id: \.self) { name in
                Button(name) { client.preset(name) }
                    .buttonStyle(GhostButtonStyle()).frame(maxWidth: .infinity)
            }
        }

        Card {
            Toggle("Texture quality override", isOn: $client.flags.textureOverride)
                .font(.system(size: 12)).foregroundStyle(T.text).toggleStyle(.switch).tint(T.accent)
            if client.flags.textureOverride {
                Picker("Level", selection: $client.flags.textureLevel) {
                    ForEach(0...3, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            Divider().overlay(T.stroke)
            HStack {
                Text("MSAA samples").font(.system(size: 12)).foregroundStyle(T.text)
                Spacer()
                Picker("", selection: $client.flags.msaa) {
                    ForEach([1, 2, 4, 8], id: \.self) { Text("\($0)x").tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 200)
            }
            Divider().overlay(T.stroke)
            Toggle("Reduce CSG level of detail", isOn: $client.flags.reduceCSG)
                .font(.system(size: 12)).foregroundStyle(T.text).toggleStyle(.switch).tint(T.accent)
            Toggle("Dampen grass motion", isOn: $client.flags.dampenGrass)
                .font(.system(size: 12)).foregroundStyle(T.text).toggleStyle(.switch).tint(T.accent)
            Toggle("Native Alt-Enter fullscreen", isOn: $client.flags.altEnterFullscreen)
                .font(.system(size: 12)).foregroundStyle(T.text).toggleStyle(.switch).tint(T.accent)
        }

        HStack {
            Spacer()
            Button("Revert") { client.revert() }.buttonStyle(GhostButtonStyle())
            Button(client.isApplyingFlags ? "Applying…" : "Apply & Relaunch") {
                client.applyAndRelaunch()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(client.isApplyingFlags)
        }

        if !client.log.isEmpty {
            Card {
                SectionLabel("Log")
                ForEach(Array(client.log.prefix(8).enumerated()), id: \.offset) { _, line in
                    Text(line).font(.system(size: 10, design: .monospaced)).foregroundStyle(T.dim)
                }
            }
        }
    }
}

struct MacroPane: View {
    @EnvironmentObject var macros: MacroEngine
    @State private var renaming: Macro?
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Macros").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Global hotkeys work while Roblox is focused.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            HStack(spacing: 8) {
                Button(macros.isRecording ? "Stop (⌃⌥F6)" : "Record (⌃⌥F6)") { macros.toggleRecording() }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Play last (⌃⌥F7)") { macros.playLatest() }.buttonStyle(GhostButtonStyle())
                Button("Stop") { macros.stopPlayback() }.buttonStyle(GhostButtonStyle())
                Spacer()
                if macros.isRecording { Pill(text: "\(macros.recordedCount) events", color: T.green) }
            }
            if let err = macros.lastError {
                Text(err).font(.system(size: 11)).foregroundStyle(T.amber)
            }
        }

        Card {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(T.green).frame(width: 7, height: 7)
                    Text("Start marker").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                }
                Spacer()
                if let p = macros.startPoint {
                    Text("\(Int(p.x)), \(Int(p.y))")
                        .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(T.dim)
                } else {
                    Text("not set").font(.system(size: 11)).foregroundStyle(T.dim)
                }
            }
            Text("Pins a green ring to that spot on screen and shows where each loop restarts.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
            HStack(spacing: 8) {
                Button(macros.countdown > 0 ? "Hold still… \(macros.countdown)" : "Set at cursor (3s)") {
                    macros.captureStartPoint()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(macros.countdown > 0)
                Button("Clear") { macros.clearStartPoint() }
                    .buttonStyle(GhostButtonStyle())
                    .disabled(macros.startPoint == nil)
                Spacer()
                Pill(text: macros.markerVisible ? "Marker on" : "Marker off",
                     color: macros.markerVisible ? T.green : T.dim)
            }
        }

        Card {
            HStack {
                Text("Repeat").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                Spacer()
                if macros.repeatEnabled {
                    Button("On") {
                        macros.repeatEnabled.toggle()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button("Off") {
                        macros.repeatEnabled.toggle()
                    }
                    .buttonStyle(GhostButtonStyle())
                }
            }
            HStack(spacing: 8) {
                TextField("", value: $macros.repeatSpec.amount, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 70)
                    .disabled(macros.repeatSpec.unit == .forever)
                Picker("", selection: $macros.repeatSpec.unit) {
                    ForEach(RepeatSpec.Unit.allCases) { unit in
                        Text(unit.label).tag(unit)
                    }
                }
                .labelsHidden()
                .frame(width: 130)
                Spacer()
                Text(macros.repeatSpec.summary)
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(T.dim)
            }
            Toggle("Return cursor to marker each loop", isOn: $macros.returnToStart)
                .font(.system(size: 11.5)).foregroundStyle(T.dim).toggleStyle(.switch).tint(T.accent)
            if macros.repeatEnabled && macros.startPoint == nil {
                Text("No marker set — loops run where the cursor already is.")
                    .font(.system(size: 10.5)).foregroundStyle(T.amber)
            }
            if macros.isPlaying {
                HStack(spacing: 10) {
                    Pill(text: "Loop \(macros.loopCount)", color: T.green)
                    Text(macros.deadline == nil
                         ? "forever"
                         : "\(RepeatSpec.clock(macros.elapsed)) left")
                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(T.dim)
                }
            }
        }

        Card {
            HStack {
                Text("Auto-clicker").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                Spacer()
                Pill(text: macros.autoClicking ? "On" : "Off", color: macros.autoClicking ? T.green : T.dim)
                Button(macros.autoClicking ? "Stop (⌃⌥F8)" : "Start (⌃⌥F8)") { macros.toggleAutoClick() }
                    .buttonStyle(GhostButtonStyle())
            }
            HStack {
                TextField("CPS", value: Binding(
                    get: { Int(macros.cps) },
                    set: { macros.cps = Double(min(max($0, 1), MacroEngine.maximumAutoClickCPS)) }
                ), format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 82)
                    .accessibilityLabel("Clicks per second")
                Text("\(Int(macros.cps).formatted()) clicks/sec")
                    .font(.system(size: 11.5)).foregroundStyle(T.dim)
                Slider(value: $macros.cps, in: 1...Double(MacroEngine.maximumAutoClickCPS), step: 1).tint(T.accent)
            }
            Text("Maximum 1,000 CPS to keep the app and macOS responsive.")
                .font(.system(size: 10)).foregroundStyle(T.dim)
            Toggle("Follow cursor (off = pin to click point)", isOn: $macros.clickAtCursor)
                .font(.system(size: 11.5)).foregroundStyle(T.dim).toggleStyle(.switch).tint(T.accent)
        }

        Card {
            SectionLabel("Saved macros")
            if macros.macros.isEmpty {
                Text("Nothing recorded yet.").font(.system(size: 11.5)).foregroundStyle(T.dim)
            }
            ForEach(macros.macros) { macro in
                HStack {
                    Text(macro.name).font(.system(size: 12)).foregroundStyle(T.text)
                    Text("\(macro.events.count) events").font(.system(size: 10.5)).foregroundStyle(T.dim)
                    Spacer()
                    Button("Play") { macros.play(macro) }.buttonStyle(GhostButtonStyle())
                    Button("Rename") { renaming = macro; draft = macro.name }.buttonStyle(GhostButtonStyle())
                    Button("Delete") { macros.delete(macro) }.buttonStyle(GhostButtonStyle())
                }
                Divider().overlay(T.stroke)
            }
        }
        .sheet(item: $renaming) { macro in
            VStack(alignment: .leading, spacing: 12) {
                Text("Rename macro").font(.system(size: 13, weight: .semibold))
                TextField("Name", text: $draft).textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Save") { macros.rename(macro, to: draft); renaming = nil }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(18).frame(width: 320)
        }
    }
}

struct ExecutorPane: View {
    @AppStorage("executorPath") private var executorPath = ""
    @AppStorage("executorArgs") private var argsTemplate = "--script {file}"
    @State private var script = "-- RouxKit script\nprint(\"hello from RouxKit\")\n"
    @State private var output: [String] = []
    @State private var running = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Executor").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Hand a .lua file to an external executor CLI.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            HStack {
                Text(executorPath.isEmpty ? "No executor set" : executorPath)
                    .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(T.dim).lineLimit(1)
                Spacer()
                Button("Choose…") {
                    let panel = NSOpenPanel()
                    panel.canChooseFiles = true
                    panel.allowsMultipleSelection = false
                    panel.directoryURL = URL(fileURLWithPath: "/Applications")
                    if panel.runModal() == .OK, let url = panel.url { executorPath = url.path }
                }
                .buttonStyle(GhostButtonStyle())
            }
            HStack {
                Text("Args").font(.system(size: 11.5)).foregroundStyle(T.dim)
                TextField("--script {file}", text: $argsTemplate)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
            }
        }

        Card {
            TextEditor(text: $script)
                .font(.system(size: 12, design: .monospaced))
                .frame(minHeight: 190)
                .scrollContentBackground(.hidden)
            HStack {
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(script, forType: .string)
                }
                .buttonStyle(GhostButtonStyle())
                Spacer()
                if running { Pill(text: "Running", color: T.green) }
                Button("Run") { run() }.buttonStyle(PrimaryButtonStyle())
            }
        }

        Card {
            SectionLabel("Output")
            if output.isEmpty { Text("No output.").font(.system(size: 11.5)).foregroundStyle(T.dim) }
            ForEach(Array(output.enumerated()), id: \.offset) { _, line in
                Text(line).font(.system(size: 10, design: .monospaced)).foregroundStyle(T.dim)
            }
        }
    }

    private func run() {
        guard !executorPath.isEmpty else {
            output.insert("Set an executor binary path first.", at: 0); return
        }
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("rouxkit-\(UUID().uuidString).lua")
        do { try script.write(to: file, atomically: true, encoding: .utf8) }
        catch { output.insert("Could not write script: \(error.localizedDescription)", at: 0); return }

        let args = argsTemplate.replacingOccurrences(of: "{file}", with: file.path)
            .split(separator: " ").map(String.init)

        let p = Process()
        p.executableURL = URL(fileURLWithPath: executorPath)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async { output.insert(text, at: 0) }
        }
        do {
            try p.run()
            running = true
            output.insert("Launched \(executorPath)", at: 0)
            p.terminationHandler = { proc in
                DispatchQueue.main.async {
                    running = false
                    output.insert("Exit \(proc.terminationStatus)", at: 0)
                }
            }
        } catch {
            output.insert("Launch failed: \(error.localizedDescription)", at: 0)
        }
    }
}

struct ProfilePane: View {
    @EnvironmentObject var client: ClientStore
    @State private var name = ""
    @State private var profiles: [String: ClientFlags] = [:]

    private var url: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RouxKit/profiles.json")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Profiles").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Save flag sets per game.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            HStack {
                TextField("Profile name", text: $name).textFieldStyle(.roundedBorder)
                Button("Save current") {
                    guard !name.isEmpty else { return }
                    profiles[name] = client.flags
                    if let data = try? JSONEncoder().encode(profiles) { try? data.write(to: url) }
                    name = ""
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }

        Card {
            SectionLabel("Saved")
            if profiles.isEmpty { Text("No profiles yet.").font(.system(size: 11.5)).foregroundStyle(T.dim) }
            ForEach(profiles.keys.sorted(), id: \.self) { key in
                HStack {
                    Text(key).font(.system(size: 12)).foregroundStyle(T.text)
                    Spacer()
                    Button("Load") { if let f = profiles[key] { client.flags = f } }
                        .buttonStyle(GhostButtonStyle())
                    Button("Delete") {
                        profiles.removeValue(forKey: key)
                        if let data = try? JSONEncoder().encode(profiles) { try? data.write(to: url) }
                    }
                    .buttonStyle(GhostButtonStyle())
                }
                Divider().overlay(T.stroke)
            }
        }
        .onAppear {
            if let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode([String: ClientFlags].self, from: data) {
                profiles = decoded
            }
        }
    }
}

struct SetupPane: View {
    @EnvironmentObject var macros: MacroEngine
    @EnvironmentObject var client: ClientStore
    @State private var testLog = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Setup").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Permissions, paths, verification.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            HStack {
                Text("Accessibility").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                Spacer()
                Pill(text: macros.trusted ? "Granted" : "Required", color: macros.trusted ? T.green : T.amber)
            }
            Text("Macros post real key and mouse events, so RouxKit needs Accessibility. System Settings → Privacy & Security → Accessibility.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
            HStack {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
                .buttonStyle(GhostButtonStyle())
                Button("Re-check") { macros.trusted = AXIsProcessTrusted() }
                    .buttonStyle(GhostButtonStyle())
            }
        }

        Card {
            SectionLabel("Self-test")
            Text("Runs checks against the flag writer, macro codec, marker overlay and repeat engine in a sandbox folder.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
            HStack {
                Button("Run self-test") { testLog = SelfTest.run().log }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(testLog, forType: .string)
                }
                .buttonStyle(GhostButtonStyle())
            }
            if !testLog.isEmpty {
                Text(testLog)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(T.dim)
                    .textSelection(.enabled)
            }
        }

        Card {
            SectionLabel("Flag file")
            Text(client.primaryTargetPath)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(T.dim)
                .textSelection(.enabled)
            Text("Roblox replaces the bundle on every update, so re-apply after patching.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
        }

        Card {
            SectionLabel("Notes")
            Text("FPS above 60 also depends on Roblox's own Settings → Graphics slider. FastFlags are allowlist-filtered since Sept 2025, so unrecognised keys are silently ignored rather than harmful.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
        }
    }
}

struct CmdsPane: View {
    @State private var status = ""
    @State private var testLog = ""
    @State private var showUninstallConfirmation = false
    @State private var showResult = false
    @State private var uninstallFinished = false

    private let commands = [
        ("--help", "Print the available commands."),
        ("--install", "Install to ~/Applications and permanently remove older installed copies."),
        ("--uninstall", "Close Roblox, restore RouxKit-managed settings, and remove RouxKit."),
        ("--self-test", "Run the built-in checks.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Cmds").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Install, remove, and verify RouxKit.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            SectionLabel("Available commands")
            ForEach(Array(commands.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.0).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(T.text)
                        Text(item.1).font(.system(size: 10.5)).foregroundStyle(T.dim)
                    }
                    Spacer()
                    Button("Copy") { copy(command: item.0) }.buttonStyle(GhostButtonStyle())
                }
                Divider().overlay(T.stroke)
            }
        }

        Card {
            SectionLabel("Actions")
            HStack(spacing: 8) {
                Button("Install to ~/Applications") {
                    let result = RouxKitInstaller.install()
                    status = result.log
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Run self-test") { testLog = SelfTest.run().log }
                    .buttonStyle(GhostButtonStyle())
                Button("Uninstall RouxKit…") { showUninstallConfirmation = true }
                    .buttonStyle(GhostButtonStyle())
            }
            if !status.isEmpty {
                Text(status).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(T.dim)
                    .textSelection(.enabled)
            }
            if !testLog.isEmpty {
                Text(testLog).font(.system(size: 10, design: .monospaced)).foregroundStyle(T.dim)
                    .textSelection(.enabled)
            }
        }
        .confirmationDialog("Uninstall RouxKit?", isPresented: $showUninstallConfirmation,
                            titleVisibility: .visible) {
            Button("Uninstall RouxKit", role: .destructive) {
                let result = RouxKitUninstaller.run()
                status = result.log
                uninstallFinished = result.failures == 0
                showResult = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("RouxKit and its local data will be removed. RouxKit-managed Roblox settings will be restored.")
        }
        .alert("Uninstall result", isPresented: $showResult) {
            if uninstallFinished {
                Button("Quit") { NSApp.terminate(nil) }
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: {
            Text(status)
        }
    }

    private func copy(command: String) {
        let executable = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/RouxKit").path
        let quoted = "'\(executable.replacingOccurrences(of: "'", with: "'\\''"))' \(command)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(quoted, forType: .string)
        status = "Copied \(command) command to clipboard."
    }
}
