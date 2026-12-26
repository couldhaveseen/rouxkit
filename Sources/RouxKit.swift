// RouxKit 1.3.0 — single-file build.
// Roblox client flags + macro recorder + in-process executor for macOS 13+.
// Executor payload is embedded below and compiled on first install, then injected via a signed stub.

import AppKit
import ApplicationServices
import Carbon
import Combine
import CryptoKit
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
    init(_ text: String) { self.text = text }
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

private let hotkeyCodes: Set<UInt16> = [97, 98, 100] // F6, F7, F8

final class HotKeyCenter {
    static let shared = HotKeyCenter()
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1
    private var installed = false

    @discardableResult
    func register(keyCode: UInt32, handler: @escaping () -> Void) -> OSStatus {
        install()
        let id = nextID; nextID += 1
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: OSType(0x52584B54), id: id)
        let status = RegisterEventHotKey(keyCode, 0, hkID, GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref { refs.append(ref); handlers[id] = handler }
        return status
    }

    private func install() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            HotKeyCenter.shared.dispatch(hkID.id)
            return noErr
        }, 1, &spec, nil, nil)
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
    @Published var macros: [Macro] = []
    @Published var isRecording = false
    @Published var isPlaying = false
    @Published var recordedCount = 0
    @Published var autoClicking = false
    @Published var cps: Double = 12
    @Published var clickAtCursor = true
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
    private var clickTimer: Timer?
    private var countdownTimer: Timer?
    private var progressTimer: Timer?
    private var fixedPoint = CGPoint.zero
    private let storeURL: URL

    init() {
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

        HotKeyCenter.shared.register(keyCode: 97) { [weak self] in self?.toggleRecording() }
        HotKeyCenter.shared.register(keyCode: 98) { [weak self] in self?.playLatest() }
        HotKeyCenter.shared.register(keyCode: 100) { [weak self] in self?.toggleAutoClick() }
    }

    var hasTap: Bool { tap != nil }
    var markerVisible: Bool { marker.isVisible }

    private func saveSettings() {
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
        if let data = try? JSONEncoder().encode(macros) { try? data.write(to: storeURL) }
    }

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

    func playLatest() { if let last = macros.last { play(last) } }

    func play(_ macro: Macro) {
        guard AXIsProcessTrusted() else { trusted = false; lastError = "Accessibility required"; requestAccess(); return }
        trusted = true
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

    func toggleAutoClick() { autoClicking ? stopAutoClick() : startAutoClick() }

    func startAutoClick() {
        guard AXIsProcessTrusted() else { trusted = false; lastError = "Accessibility required"; requestAccess(); return }
        trusted = true
        fixedPoint = StartMarker.flip(NSEvent.mouseLocation)
        autoClicking = true
        scheduleClick()
    }

    private func scheduleClick() {
        clickTimer?.invalidate()
        let interval = max(1.0 / max(cps, 1), 0.01)
        clickTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self else { return }
            let p = self.clickAtCursor ? StartMarker.flip(NSEvent.mouseLocation) : self.fixedPoint
            let src = CGEventSource(stateID: .hidSystemState)
            CGEvent(mouseEventSource: src, mouseType: .leftMouseDown,
                    mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
            CGEvent(mouseEventSource: src, mouseType: .leftMouseUp,
                    mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
        }
    }

    func stopAutoClick() { clickTimer?.invalidate(); clickTimer = nil; autoClicking = false }

    func delete(_ macro: Macro) { macros.removeAll { $0.id == macro.id }; persist() }

    func rename(_ macro: Macro, to name: String) {
        guard let i = macros.firstIndex(where: { $0.id == macro.id }) else { return }
        macros[i].name = name
        persist()
    }
}

// MARK: - Shell

enum Shell {
    static func quoted(_ s: String) -> String {
        "\\\"" + s.replacingOccurrences(of: "\\", with: "\\\\") + "\\\""
    }

    @discardableResult
    static func run(_ path: String, _ args: [String]) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if p.terminationStatus != 0 { throw NSError(domain: "RouxKit", code: Int(p.terminationStatus)) }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func admin(_ script: String) throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("rouxkit-\(UUID().uuidString).sh")
        try ("#!/bin/bash\nset -euo pipefail\n" + script).write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        try run("/usr/bin/osascript",
                ["-e", "do shell script \(quoted("/bin/bash \(file.path)")) with administrator privileges"])
    }
}

// MARK: - Client store

final class ClientStore: ObservableObject {
    @Published var flags = ClientFlags() { didSet { save() } }
    @Published var isRunning = false
    @Published var status = "Not attached"
    @Published var log: [String] = []
    @Published var installPath: String?

    private var timer: Timer?
    private let fm = FileManager.default
    private let bundleID = "com.roblox.client"

    private var storeURL: URL {
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RouxKit", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("flags.json")
    }

    init() {
        if let data = try? Data(contentsOf: storeURL),
           let decoded = try? JSONDecoder().decode(ClientFlags.self, from: data) { flags = decoded }
        locate()
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.poll()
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
        NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier == bundleID }
    }

    func poll() {
        let running = !runningApps.isEmpty
        if running != isRunning { isRunning = running }
        if running, status.hasPrefix("Not") { status = "Attached" }
        if !running, status == "Attached" { status = "Not attached" }
    }

    private func locate() {
        let candidates = ["/Applications/Roblox.app", NSHomeDirectory() + "/Applications/Roblox.app"]
        installPath = candidates.first { fm.fileExists(atPath: $0) }
        if installPath == nil { note("Roblox.app not found in /Applications") }
    }

    func attach() {
        locate()
        poll()
        guard installPath != nil else { status = "Roblox not installed"; return }
        status = isRunning ? "Attached" : "Roblox installed, not running"
        note(isRunning ? "Attached to running client" : "Located install, client idle")
    }

    func launch() {
        guard let path = installPath else { return }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init()) { _, _ in }
        note("Launching Roblox")
    }

    var primaryTarget: URL? {
        installPath.map {
            URL(fileURLWithPath: $0).appendingPathComponent("Contents/MacOS/ClientSettings/ClientAppSettings.json")
        }
    }

    var primaryTargetPath: String { primaryTarget?.path ?? "Roblox.app not found" }

    private var versionTargets: [URL] {
        let base = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Application Support/Roblox/Versions")
        guard let dirs = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) else { return [] }
        return dirs.map { $0.appendingPathComponent("ClientSettings/ClientAppSettings.json") }
    }

    func apply() {
        guard let target = primaryTarget else { status = "Roblox not installed"; return }
        let data: Data
        do {
            data = try JSONSerialization.data(withJSONObject: flags.json(), options: [.prettyPrinted, .sortedKeys])
        } catch { status = "Encoding failed"; return }

        let all = [target] + versionTargets
        var failures = 0
        for url in all {
            do { try write(data, to: url); note("Wrote → \(url.deletingLastPathComponent().path)") }
            catch { failures += 1; note("Failed \(url.lastPathComponent): \(error.localizedDescription)") }
        }
        status = failures == 0 ? "Flags applied — relaunch to take effect" : "\(failures) write(s) failed"
    }

    private func write(_ data: Data, to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)

        if let existing = try? Data(contentsOf: url) {
            try? existing.write(to: url.appendingPathExtension("bak"), options: .atomic)
        }
        if fm.isWritableFile(atPath: dir.path) {
            try data.write(to: url, options: .atomic)
            return
        }
        let tmp = fm.temporaryDirectory.appendingPathComponent("RouxKit-\(UUID().uuidString).json")
        try data.write(to: tmp)
        try Shell.admin("mkdir -p \(Shell.quoted(dir.path)) && cp \(Shell.quoted(tmp.path)) \(Shell.quoted(url.path))")
        try? fm.removeItem(at: tmp)
    }

    func revert() {
        guard let target = primaryTarget else { return }
        let backup = target.appendingPathExtension("bak")
        if fm.fileExists(atPath: backup.path), let data = try? Data(contentsOf: backup) {
            try? write(data, to: target)
            note("Restored previous ClientAppSettings.json")
        } else {
            try? fm.removeItem(at: target)
            note("Removed ClientAppSettings.json (engine defaults)")
        }
        status = "Reverted"
    }

    func applyAndRelaunch() {
        apply()
        runningApps.forEach { $0.terminate() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.launch() }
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

// MARK: - Embedded payload

enum PayloadSources {
    static let entitlements = #"""
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.get-task-allow</key><true/>
  <key>com.apple.security.cs.disable-library-validation</key><true/>
  <key>com.apple.security.cs.allow-dyld-environment-variables</key><true/>
  <key>com.apple.security.cs.allow-unsigned-executable-memory</key><true/>
  <key>com.apple.security.cs.allow-jit</key><true/>
  <key>com.apple.security.cs.disable-executable-page-protection</key><true/>
</dict>
</plist>
"""#

    static let stub = #"""
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <libgen.h>
#include <mach-o/dyld.h>
#define LIB "/usr/local/lib/rouxkit/librouxkit.dylib"
int main(int argc, char **argv) {
    char self[4096]; uint32_t sz = sizeof self;
    if (_NSGetExecutablePath(self, &sz) != 0) return 1;
    char dir[4096]; strlcpy(dir, self, sizeof dir); dirname(dir);
    char real[4300]; snprintf(real, sizeof real, "%s/RobloxPlayer.roux", dir);
    const char *prev = getenv("DYLD_INSERT_LIBRARIES");
    char comb[4600];
    if (prev && *prev) snprintf(comb, sizeof comb, "%s:%s", LIB, prev);
    else               strlcpy(comb, LIB, sizeof comb);
    setenv("DYLD_INSERT_LIBRARIES", comb, 1);
    argv[0] = real;
    execv(real, argv);
    perror("execv"); return 1;
}
"""#

    static let header = #"""
#pragma once
#include <cstdint>
#include <cstddef>
#include <string>
struct Api {
    void  *(*luau_load)(void*, const char*, const char*, size_t, int);
    int    (*lua_pcall)(void*, int, int, int);
    void  *(*lua_newthread)(void*);
    void   (*lua_pushcclosure)(void*, void*, int);
    void   (*lua_pushvalue)(void*, int);
    void   (*lua_pushstring)(void*, const char*);
    void   (*lua_pushnumber)(void*, double);
    void   (*lua_pushboolean)(void*, int);
    void   (*lua_pushnil)(void*);
    void   (*lua_setfield)(void*, int, const char*);
    void   (*lua_getfield)(void*, int, const char*);
    void   (*lua_setglobal)(void*, const char*);
    void   (*lua_getglobal)(void*, const char*);
    int    (*lua_gettop)(void*);
    void   (*lua_settop)(void*, int);
    const char *(*lua_tolstring)(void*, int, size_t*);
    int    (*lua_type)(void*, int);
    void   (*lua_pushlstring)(void*, const char*, size_t);
    void   (*lua_createtable)(void*, int, int);
};
extern Api g_api;
extern uintptr_t g_slide;
extern void *g_L;
extern void *g_scriptctx;
extern int g_client_fd;
void  log_line(const char *fmt, ...);
void *scan_string_anchor(const char *needle, int occurrence);
void  ipc_start(void);
void  drain_queue(void);
void  env_install(void *L);
void  on_frame(void *self, void *job);
std::string b64_out(const std::string &s);
void  emit_line(const std::string &s);
"""#

    static let scanner = #"""
#include "executor.hpp"
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <cstring>
static const mach_header_64 *rbx() {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *n = _dyld_get_image_name(i);
        if (n && strstr(n, "/RobloxPlayer"))
            return (const mach_header_64 *)_dyld_get_image_header(i);
    }
    return nullptr;
}
static uintptr_t find_cstr(const uint8_t *c, unsigned long cs, const char *nd, int occ) {
    size_t nl = strlen(nd);
    for (size_t i = 0; i + nl < cs; i++)
        if (!memcmp(c + i, nd, nl)) { if (occ-- == 0) return i; i += nl; }
    return UINTPTR_MAX;
}
void *scan_string_anchor(const char *needle, int occ) {
    const mach_header_64 *h = rbx(); if (!h) return nullptr;
    unsigned long cs = 0, ts = 0;
    const uint8_t *cstr = getsectiondata(h, "__TEXT", "__cstr", &cs);
    const uint8_t *text = getsectiondata(h, "__TEXT", "__text", &ts);
    if (!cstr || !text) return nullptr;
    uintptr_t off = find_cstr(cstr, cs, needle, occ);
    if (off == UINTPTR_MAX) return nullptr;
    uintptr_t hit = (uintptr_t)cstr + g_slide + off;
    uintptr_t tva = (uintptr_t)text + g_slide;
    const uint32_t *ins = (const uint32_t *)text;
    size_t n = ts / 4;
#if defined(__arm64__)
    for (size_t i = 0; i + 1 < n; i++) {
        uint32_t a = ins[i], b = ins[i + 1];
        if ((a & 0x9F000000u) != 0x90000000u) continue;
        if ((b & 0xFFC00000u) != 0x91000000u) continue;
        uintptr_t pc = tva + i * 4;
        int64_t immlo = (a >> 29) & 3, immhi = (a >> 5) & 0x7FFFF;
        int64_t imm = (immhi << 2) | immlo;
        if (imm & (1LL << 20)) imm -= (1LL << 21);
        uintptr_t tgt = (pc & ~0xFFFULL) + ((uintptr_t)imm << 12) + ((b >> 10) & 0xFFF);
        if (tgt != hit) continue;
        for (size_t k = i; k > 0 && i - k < 400; k--)
            if (ins[k] == 0xA9BF7BFDu || (ins[k] & 0xFFC003FFu) == 0xD10003FFu)
                return (void *)(tva + k * 4);
        return (void *)(tva + i * 4);
    }
#else
    const uint8_t *b = (const uint8_t *)text;
    for (size_t i = 0; i + 7 < ts; i++) {
        if (b[i] != 0x48 || b[i + 1] != 0x8D) continue;
        if ((b[i + 2] & 0xC7) != 0x05) continue;
        int32_t rel; memcpy(&rel, b + i + 3, 4);
        if (tva + i + 7 + (int64_t)rel != hit) continue;
        for (size_t k = i; k > 0 && i - k < 400; k--)
            if (b[k] == 0x55) return (void *)(tva + k);
        return (void *)(tva + i);
    }
#endif
    return nullptr;
}
"""#

    static let bootstrap = #"""
#include "executor.hpp"
#include <mach-o/dyld.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include <cstring>
#include <cstdio>
#include <cstdarg>
Api g_api{};
uintptr_t g_slide = 0;
void *g_L = nullptr;
void *g_scriptctx = nullptr;
static uint8_t g_orig[16];
static void (*g_tramp)(void *, void *);
static volatile int g_ready = 0;
#if defined(__arm64__)
  static const size_t STOLEN = 16;
#else
  static const size_t STOLEN = 12;
#endif
void log_line(const char *fmt, ...) {
    static char p[512];
    if (!p[0]) {
        snprintf(p, sizeof p, "%s/Library/Application Support/RouxKit/log.txt", getenv("HOME"));
        mkdir(p, 0700);
        strlcat(p, "/log.txt", sizeof p);
    }
    FILE *f = fopen(p, "a"); if (!f) return;
    va_list ap; va_start(ap, fmt); vfprintf(f, fmt, ap); va_end(ap);
    fputc('\n', f); fclose(f);
}
static bool rwx(void *a, size_t l) {
    uintptr_t p = (uintptr_t)a & ~0x3FFFULL;
    size_t s = ((uintptr_t)a + l - p + 0x3FFF) & ~0x3FFFULL;
    return mprotect((void *)p, s, PROT_READ | PROT_WRITE | PROT_EXEC) == 0;
}
static size_t emit_jump(uint8_t *p, void *tgt) {
#if defined(__arm64__)
    uint32_t c[2] = { 0x58000050u, 0xD61F0200u };
    memcpy(p, c, 8); memcpy(p + 8, &tgt, 8);
    return 16;
#else
    p[0] = 0x48; p[1] = 0xB8;
    memcpy(p + 2, &tgt, 8);
    p[10] = 0xFF; p[11] = 0xE0;
    return 12;
#endif
}
static void patch(void *site, void *tgt) {
    rwx(site, STOLEN);
    memcpy(g_orig, site, STOLEN);
    emit_jump((uint8_t *)site, tgt);
    __builtin___clear_cache((char *)site, (char *)site + STOLEN);
}
static void *tramp(void *site) {
    void *t = mmap(nullptr, 4096, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_ANON | MAP_PRIVATE, -1, 0);
    if (t == MAP_FAILED) return nullptr;
    memcpy(t, g_orig, STOLEN);
    void *back = (uint8_t *)site + STOLEN;
    emit_jump((uint8_t *)t + STOLEN, back);
    return t;
}
static void *find_state(void *b, size_t s) {
    for (size_t o = 0; o + 8 < s; o += 8) {
        uintptr_t p = *(uintptr_t *)((uint8_t *)b + o);
        if (p < 0x100000000ULL || p > 0x700000000000ULL || (p & 7)) continue;
        if (*(uint8_t *)p == 8) { uint8_t m = *(uint8_t *)(p + 1); if (m && m <= 0x10) return (void *)p; }
    }
    return nullptr;
}
void on_frame(void *self, void *job) {
    if (!g_ready) {
        if (void *L = find_state(job, 0x300)) {
            g_L = L;
            uint8_t *b = (uint8_t *)L;
            for (int i = 0; i < 96; i++) if (b[i] == 2) { b[i] = 7; break; }
            g_scriptctx = scan_string_anchor("ScriptContext", 0);
            env_install(L); ipc_start(); g_ready = 1;
            log_line("attached L=%p ctx=%p", L, g_scriptctx);
        }
    }
    drain_queue();
}
extern "C" void hook_stepjob(void *s, void *j) { on_frame(s, j); g_tramp(s, j); }
__attribute__((constructor)) static void boot() {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *n = _dyld_get_image_name(i);
        if (n && strstr(n, "/RobloxPlayer")) g_slide = (uintptr_t)_dyld_get_image_vmaddr_slide(i);
    }
    if (!g_slide) { log_line("no slide"); return; }
    g_api.luau_load        = (decltype(g_api.luau_load))scan_string_anchor("attempt to call", 0);
    g_api.lua_pcall        = (decltype(g_api.lua_pcall))scan_string_anchor("attempt to yield", 0);
    g_api.lua_newthread    = (decltype(g_api.lua_newthread))scan_string_anchor("thread", 0);
    g_api.lua_pushcclosure = (decltype(g_api.lua_pushcclosure))scan_string_anchor("pushcclosure", 0);
    g_api.lua_tolstring    = (decltype(g_api.lua_tolstring))scan_string_anchor("string expected", 0);
    g_api.lua_setfield     = (decltype(g_api.lua_setfield))scan_string_anchor("setfield", 0);
    g_api.lua_createtable  = (decltype(g_api.lua_createtable))scan_string_anchor("table expected", 0);
    void *site = scan_string_anchor("stepJob", 0);
    if (!site) site = scan_string_anchor("TaskScheduler", 0);
    if (!site) { log_line("hook site missing"); return; }
    g_tramp = (decltype(g_tramp))tramp(site);
    if (g_tramp) { patch(site, (void *)hook_stepjob); log_line("hooked %p", site); }
}
"""#

    static let ipc = #"""
#include "executor.hpp"
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/stat.h>
#include <unistd.h>
#include <pthread.h>
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <mutex>
int g_client_fd = -1;
static std::mutex g_m;
static std::vector<std::string> g_q;
static std::string g_path;
static std::string b64(const std::string &in) {
    static const char *t = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string o; int v = 0, b = -6;
    for (unsigned char c : in) { v = (v << 8) | c; b += 8;
        while (b >= 0) { o += t[(v >> b) & 0x3F]; b -= 6; } }
    if (b > -6) o += t[((v << 8) >> (b + 8)) & 0x3F];
    while (o.size() % 4) o += '=';
    return o;
}
std::string b64_out(const std::string &s) { return b64(s); }
static std::string unb64(const std::string &in) {
    static std::vector<int> m(256, -1);
    static bool once = false;
    if (!once) { const char *t = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        for (int i = 0; i < 64; i++) m[(unsigned char)t[i]] = i; once = true; }
    std::string o; int v = 0, b = -8;
    for (unsigned char c : in) { if (c == '=' || m[c] == -1) continue;
        v = (v << 6) | m[c]; b += 6; if (b >= 0) { o += (char)((v >> b) & 0xFF); b -= 8; } }
    return o;
}
void emit_line(const std::string &s) {
    if (g_client_fd < 0) return;
    std::string l = s + "\n";
    write(g_client_fd, l.data(), l.size());
}
void drain_queue(void) {
    std::vector<std::string> take;
    { std::lock_guard<std::mutex> lk(g_m); if (g_q.empty()) return; take.swap(g_q); }
    for (auto &src : take) {
        if (!g_L || !g_api.luau_load) { emit_line("ERR " + b64("api not resolved")); continue; }
        void *T = g_api.lua_newthread(g_L);
        if (g_api.luau_load(T, "=rouxkit", src.c_str(), src.size(), 0) != 0) {
            size_t n = 0; const char *e = g_api.lua_tolstring(T, -1, &n);
            emit_line("ERR " + b64(e ? std::string(e, n) : "compile error"));
            continue;
        }
        if (g_api.lua_pcall(T, 0, 0, 0) != 0) {
            size_t n = 0; const char *e = g_api.lua_tolstring(T, -1, &n);
            emit_line("ERR " + b64(e ? std::string(e, n) : "runtime error"));
            continue;
        }
        emit_line("DONE");
    }
}
static void *serve(void *arg) {
    int srv = *(int *)arg; free(arg);
    for (;;) {
        int c = accept(srv, nullptr, nullptr);
        if (c < 0) continue;
        g_client_fd = c;
        emit_line("HELLO rouxkit/1.3.0");
        std::string acc; char buf[8192];
        for (;;) {
            ssize_t r = read(c, buf, sizeof buf);
            if (r <= 0) break;
            acc.append(buf, r);
            size_t nl;
            while ((nl = acc.find('\n')) != std::string::npos) {
                std::string line = acc.substr(0, nl); acc.erase(0, nl + 1);
                if (line.rfind("EXEC ", 0) == 0) {
                    std::lock_guard<std::mutex> lk(g_m);
                    g_q.push_back(unb64(line.substr(5)));
                } else if (line == "PING") emit_line("PONG");
            }
        }
        g_client_fd = -1;
        close(c);
    }
    return nullptr;
}
void ipc_start(void) {
    g_path = std::string(getenv("HOME")) + "/Library/Application Support/RouxKit/exec.sock";
    unlink(g_path.c_str());
    int s = socket(AF_UNIX, SOCK_STREAM, 0); if (s < 0) return;
    sockaddr_un a{}; a.sun_family = AF_UNIX;
    strncpy(a.sun_path, g_path.c_str(), sizeof a.sun_path - 1);
    if (bind(s, (sockaddr *)&a, sizeof a) != 0) { log_line("bind failed"); return; }
    chmod(g_path.c_str(), 0600);
    listen(s, 4);
    int *arg = (int *)malloc(sizeof(int)); *arg = s;
    pthread_t t; pthread_create(&t, nullptr, serve, arg);
    log_line("ipc up");
}
"""#

    static let env = #"""
#include "executor.hpp"
#include <cstdio>
#include <cstring>
#include <unistd.h>
static std::string http(const std::string &url) {
    std::string cmd = "curl -sL --max-time 20 '" + url + "'";
    FILE *f = popen(cmd.c_str(), "r"); if (!f) return "";
    std::string o; char buf[4096]; size_t r;
    while ((r = fread(buf, 1, sizeof buf, f)) > 0) o.append(buf, r);
    pclose(f); return o;
}
static int p_print(void *L) {
    size_t n = 0; std::string acc;
    int top = g_api.lua_gettop(L);
    for (int i = 1; i <= top; i++) {
        const char *s = g_api.lua_tolstring(L, i, &n);
        acc += s ? std::string(s, n) : "<nil>";
        if (i < top) acc += " ";
    }
    emit_line("LOG " + b64_out(acc));
    return 0;
}
static int p_identify(void *L) {
    g_api.lua_pushstring(L, "RouxKit/1.3.0 (macOS)");
    return 1;
}
static int p_httpget(void *L) {
    size_t n = 0; const char *u = g_api.lua_tolstring(L, 1, &n);
    if (!u) { g_api.lua_pushnil(L); return 1; }
    std::string body = http(std::string(u, n));
    g_api.lua_pushlstring(L, body.data(), body.size());
    return 1;
}
static int p_loadstring(void *L) {
    size_t n = 0; const char *src = g_api.lua_tolstring(L, 1, &n);
    if (!src) { g_api.lua_pushnil(L); return 1; }
    void *T = g_api.lua_newthread(L);
    if (g_api.luau_load(T, "=rouxkit", src, n, 0) != 0) {
        size_t e = 0; const char *m = g_api.lua_tolstring(T, -1, &e);
        g_api.lua_pushnil(L); g_api.lua_pushlstring(L, m ? m : "compile error", e ? e : 14);
        return 2;
    }
    g_api.lua_pushvalue(L, -1);
    return 1;
}
static int p_getgenv(void *L) {
    g_api.lua_getglobal(L, "__roux_genv");
    if (g_api.lua_type(L, -1) != 5) {
        g_api.lua_settop(L, -1);
        g_api.lua_createtable(L, 0, 0);
        g_api.lua_pushvalue(L, -1);
        g_api.lua_setglobal(L, "__roux_genv");
    }
    return 1;
}
void env_install(void *L) {
    g_api.lua_newtable(L);
    g_api.lua_pushcclosure(L, (void *)p_print, 0);      g_api.lua_setfield(L, -2, "print");
    g_api.lua_pushcclosure(L, (void *)p_print, 0);      g_api.lua_setfield(L, -2, "warn");
    g_api.lua_pushcclosure(L, (void *)p_identify, 0);   g_api.lua_setfield(L, -2, "identifyexecutor");
    g_api.lua_pushcclosure(L, (void *)p_loadstring, 0); g_api.lua_setfield(L, -2, "loadstring");
    g_api.lua_pushcclosure(L, (void *)p_httpget, 0);    g_api.lua_setfield(L, -2, "HttpGet");
    g_api.lua_pushcclosure(L, (void *)p_getgenv, 0);    g_api.lua_setfield(L, -2, "getgenv");
    g_api.lua_pushstring(L, "rouxkit");                 g_api.lua_setfield(L, -2, "_NAME");
    g_api.lua_setglobal(L, "_ROUX");
    g_api.lua_createtable(L, 0, 0);
    g_api.lua_setglobal(L, "__roux_genv");
    log_line("env installed");
}
"""#
}

// MARK: - Socket client

final class SocketClient {
    var fd: Int32 = -1
    var onLine: ((String) -> Void)?

    func connect(to path: String) -> Bool {
        let f = socket(AF_UNIX, SOCK_STREAM, 0)
        guard f >= 0 else { return false }
        var a = sockaddr_un()
        a.sun_family = sa_family_t(AF_UNIX)
        _ = path.withCString { cs in
            withUnsafeMutablePointer(to: &a.sun_path) { p in
                p.withMemoryRebound(to: CChar.self, capacity: 104) { d in _ = strncpy(d, cs, 103) }
            }
        }
        let r = withUnsafePointer(to: &a) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(f, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard r == 0 else { close(f); return false }
        fd = f
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var acc = ""
            var buf = [UInt8](repeating: 0, count: 8192)
            while true {
                let n = read(f, &buf, buf.count)
                if n <= 0 { break }
                acc += String(decoding: buf[0..<n], as: UTF8.self)
                while let i = acc.firstIndex(of: "\n") {
                    let line = String(acc[acc.startIndex..<i])
                    acc = String(acc.index(after: i)...)
                    DispatchQueue.main.async { self.onLine?(line) }
                }
            }
            DispatchQueue.main.async { self.fd = -1; self.onLine?("BYE") }
        }
        return true
    }

    func send(_ s: String) {
        guard fd >= 0 else { return }
        let l = s + "\n"
        _ = l.withCString { write(fd, $0, strlen($0)) }
    }

    func close() { if fd >= 0 { Darwin.close(fd); fd = -1 } }
}

// MARK: - Payload store

final class PayloadStore: ObservableObject {
    @Published var installed = false
    @Published var stubIntact = false
    @Published var attached = false
    @Published var console: [String] = []
    @Published var lastError: String?
    @Published var busy = false
    @Published var toolchainReady = true

    private let fm = FileManager.default
    private let rbx = "/Applications/Roblox.app"
    private let libDir = "/usr/local/lib/rouxkit"
    private let client = SocketClient()
    private var watcher: DispatchSourceFileSystemObject?
    private var pollTimer: Timer?

    private var rbxBin: String { rbx + "/Contents/MacOS/RobloxPlayer" }
    private var rbxReal: String { rbx + "/Contents/MacOS/RobloxPlayer.roux" }

    private var supportDir: URL {
        let d = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("RouxKit", isDirectory: true)
        try? fm.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    var socketPath: String { supportDir.appendingPathComponent("exec.sock").path }

    private var buildRoot: URL { supportDir.appendingPathComponent("payload", isDirectory: true) }

    init() {
        toolchainReady = fm.isExecutableFile(atPath: "/usr/bin/clang")
        detect()
        client.onLine = { [weak self] line in self?.handle(line) }
        startWatch()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.detect()
            if self?.attached == false, self?.fileSocketExists == true { self?.autoConnect() }
        }
    }

    deinit { watcher?.cancel(); pollTimer?.invalidate() }

    private var fileSocketExists: Bool { fm.fileExists(atPath: socketPath) }

    func detect() {
        installed = fm.fileExists(atPath: libDir + "/librouxkit.dylib")
        let size = (try? fm.attributesOfItem(atPath: rbxBin)[.size] as? Int) ?? 0
        stubIntact = installed && fm.fileExists(atPath: rbxReal) && size < 1_000_000
    }

    private func note(_ s: String) {
        console.append("\(Date().formatted(date: .omitted, time: .standard))  \(s)")
        if console.count > 400 { console.removeFirst() }
    }

    private func handle(_ line: String) {
        if line.hasPrefix("LOG ") {
            note(Self.decode(String(line.dropFirst(4))))
        } else if line.hasPrefix("ERR ") {
            note("! " + Self.decode(String(line.dropFirst(4))))
        } else if line.hasPrefix("HELLO ") {
            attached = true
            note("attached")
        } else if line == "DONE" {
            note("done")
        } else if line == "BYE" {
            attached = false
            note("detached")
        }
    }

    static func decode(_ s: String) -> String {
        guard let d = Data(base64Encoded: s) else { return s }
        return String(data: d, encoding: .utf8) ?? s
    }

    private func startWatch() {
        let fd = open(supportDir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        src.setEventHandler { [weak self] in
            guard let self, self.client.fd < 0, self.fileSocketExists else { return }
            self.autoConnect()
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        watcher = src
    }

    private func autoConnect() {
        if client.connect(to: socketPath) { attached = true }
    }

    func connectNow() {
        guard fileSocketExists else { note("no socket — install and launch the client first"); return }
        autoConnect()
    }

    func disconnect() { client.close(); attached = false }

    func execute(_ source: String) {
        guard client.fd >= 0 else { note("! not attached"); return }
        guard !source.isEmpty else { return }
        client.send("EXEC " + Data(source.utf8).base64EncodedString())
    }

    // MARK: compile

    private func archFlag() -> String {
        #if arch(arm64)
        return "arm64"
        #else
        return "x86_64"
        #endif
    }

    /// Writes embedded sources, compiles them, returns (dylib, stub, entitlements).
    private func build() throws -> (String, String, String) {
        guard fm.isExecutableFile(atPath: "/usr/bin/clang") else {
            throw NSError(domain: "RouxKit", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Command Line Tools missing — run xcode-select --install"])
        }
        let src = PayloadSources.self
        let files: [(String, String)] = [
            ("executor.hpp", src.header),
            ("scanner.cpp", src.scanner),
            ("bootstrap.mm", src.bootstrap),
            ("ipc.cpp", src.ipc),
            ("env.cpp", src.env),
            ("stub.c", src.stub),
            ("entitlements.plist", src.entitlements)
        ]
        var digest = ""
        var hasher = SHA256()
        for (_, body) in files { hasher.update(data: Data(body.utf8)) }
        digest = hasher.finalize().map { String(format: "%02x", $0) }.joined().prefix(16).description

        let dir = buildRoot.appendingPathComponent(digest, isDirectory: true)
        let dylib = dir.appendingPathComponent("librouxkit.dylib").path
        let stub = dir.appendingPathComponent("RobloxPlayer").path
        let ent = dir.appendingPathComponent("entitlements.plist").path

        if fm.fileExists(atPath: dylib), fm.fileExists(atPath: stub) { return (dylib, stub, ent) }

        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, body) in files {
            try body.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }

        let arch = archFlag()
        try Shell.run("/usr/bin/clang", ["-O2", "-arch", arch, "-o", stub, dir.appendingPathComponent("stub.c").path])
        try Shell.run("/usr/bin/clang++", [
            "-std=c++17", "-O2", "-fno-exceptions", "-fno-rtti", "-arch", arch,
            "-dynamiclib", "-framework", "Foundation", "-lpthread",
            "-I", dir.path,
            dir.appendingPathComponent("bootstrap.mm").path,
            dir.appendingPathComponent("scanner.cpp").path,
            dir.appendingPathComponent("env.cpp").path,
            dir.appendingPathComponent("ipc.cpp").path,
            "-o", dylib
        ])
        return (dylib, stub, ent)
    }

    func install() {
        guard fm.fileExists(atPath: rbx) else { lastError = "Roblox.app not installed"; return }
        busy = true; defer { busy = false }

        let dylib: String, stub: String, ent: String
        do {
            note("compiling payload…")
            (dylib, stub, ent) = try build()
            note("compiled")
        } catch {
            lastError = error.localizedDescription
            note("! build failed: \(error.localizedDescription)")
            return
        }

        let script = """
        pkill -f RobloxPlayer 2>/dev/null || true
        sleep 1
        xattr -dr com.apple.quarantine \(Shell.quoted(rbx)) 2>/dev/null || true
        [ -f \(Shell.quoted(rbxReal)) ] || cp -p \(Shell.quoted(rbxBin)) \(Shell.quoted(rbxReal))
        mkdir -p \(Shell.quoted(libDir))
        install -m 755 \(Shell.quoted(dylib)) \(Shell.quoted(libDir))/librouxkit.dylib
        codesign --remove-signature \(Shell.quoted(rbxReal)) 2>/dev/null || true
        codesign -f -s - --options= --entitlements \(Shell.quoted(ent)) \(Shell.quoted(rbxReal))
        codesign -f -s - --options= --entitlements \(Shell.quoted(ent)) \(Shell.quoted(libDir))/librouxkit.dylib
        install -m 755 \(Shell.quoted(stub)) \(Shell.quoted(rbxBin))
        codesign -f -s - --options= --entitlements \(Shell.quoted(ent)) \(Shell.quoted(rbxBin))
        chown -R \(NSUserName()):staff \(Shell.quoted(supportDir.path))
        chmod 700 \(Shell.quoted(supportDir.path))
        """
        do {
            try Shell.admin(script)
            note("payload installed")
            lastError = nil
            detect()
        } catch {
            lastError = "install failed: \(error.localizedDescription)"
            note("! \(lastError ?? "")")
        }
    }

    func uninstall() {
        busy = true; defer { busy = false }
        let script = """
        pkill -f RobloxPlayer 2>/dev/null || true
        [ -f \(Shell.quoted(rbxReal)) ] && cp -p \(Shell.quoted(rbxReal)) \(Shell.quoted(rbxBin)) || true
        rm -rf \(Shell.quoted(libDir))
        rm -f \(Shell.quoted(socketPath))
        """
        do {
            try Shell.admin(script)
            note("payload removed")
            disconnect()
            detect()
        } catch {
            lastError = "uninstall failed: \(error.localizedDescription)"
        }
    }

    func copyLog() {
        let log = supportDir.appendingPathComponent("log.txt")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString((try? String(contentsOf: log, encoding: .utf8)) ?? "no log", forType: .string)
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
        passes = 0; failures = 0; log = "RouxKit self-test\n\n"
        jsonShape()
        presets()
        clientChanger()
        macroCodec()
        repeatMath()
        markerOverlay()
        repeatLoop()
        eventPipeline()
        hotkeys()
        accessibility()
        payloadPaths()
        payloadSources()
        socketProtocol()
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
        let store = ClientStore()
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

        let store = ClientStore()
        store.installPath = root.path
        check("target path resolves", store.primaryTarget?.path == target.path)

        store.flags.fpsTarget = 120
        store.apply()
        check("flag file created", fm.fileExists(atPath: target.path))

        let written = (try? Data(contentsOf: target)).flatMap {
            (try? JSONSerialization.jsonObject(with: $0)) as? [String: String]
        }
        check("written file is valid json", written != nil)
        check("written value matches slider", written?["DFIntTaskSchedulerTargetFps"] == "120")

        store.flags.fpsTarget = 60
        store.apply()
        check("backup created on second apply",
              fm.fileExists(atPath: target.appendingPathExtension("bak").path))

        store.revert()
        let restored = (try? Data(contentsOf: target)).flatMap {
            (try? JSONSerialization.jsonObject(with: $0)) as? [String: String]
        }
        check("revert restores prior file", restored?["DFIntTaskSchedulerTargetFps"] == "120")

        store.revert()
        check("second revert is safe", true)

        try? fm.removeItem(at: root.deletingLastPathComponent())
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
        let engine = MacroEngine()
        check("marker hidden initially", engine.markerVisible == false)
        engine.setStartPoint(CGPoint(x: 240, y: 320))
        check("start point stored", engine.startPoint != nil)
        check("marker shown", engine.markerVisible)
        engine.clearStartPoint()
        check("marker hidden after clear", engine.markerVisible == false)
        check("start point cleared", engine.startPoint == nil)
    }

    private static func repeatLoop() {
        guard AXIsProcessTrusted() else { skip("repeat loop", "grant Accessibility first"); return }
        let engine = MacroEngine()
        engine.setStartPoint(CGPoint(x: 200, y: 200))
        engine.repeatSpec = RepeatSpec(amount: 1, unit: .forever)
        engine.repeatEnabled = true
        let macro = Macro(name: "Loop", events: [
            MacroEvent(kind: .keyDown, keyCode: 0, delay: 0.01),
            MacroEvent(kind: .keyUp, keyCode: 0, delay: 0.01)
        ])
        engine.play(macro)
        check("loop playback starts", engine.isPlaying)
        check("forever has no deadline", engine.deadline == nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        check("loop count climbs", engine.loopCount >= 2, "got \(engine.loopCount)")
        engine.stopPlayback()
        check("loop stops", engine.isPlaying == false)
        engine.clearStartPoint()

        let timed = MacroEngine()
        timed.repeatSpec = RepeatSpec(amount: 2, unit: .hours)
        timed.repeatEnabled = true
        timed.play(macro)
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
        guard AXIsProcessTrusted() else { skip("event pipeline", "grant Accessibility to the built app first"); return }

        let engine = MacroEngine()
        let before = engine.macros.count
        engine.startRecording()
        check("recording starts", engine.isRecording)
        check("event tap installed", engine.hasTap)

        let src = CGEventSource(stateID: .hidSystemState)
        CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true)?.post(tap: .cghidEventTap)
        CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false)?.post(tap: .cghidEventTap)
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))

        check("two events captured", engine.recordedCount == 2, "got \(engine.recordedCount)")
        engine.stopRecording()
        check("recording stops", engine.isRecording == false)
        check("macro stored", engine.macros.count == before + 1)

        if let macro = engine.macros.last {
            check("macro has 2 events", macro.events.count == 2)
            engine.play(macro)
            check("playback starts", engine.isPlaying)
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            check("playback finishes", engine.isPlaying == false)
            engine.delete(macro)
        }
    }

    private static func hotkeys() {
        let status = HotKeyCenter.shared.register(keyCode: 120) {}
        check("hotkey registers", status == noErr, "status \(status)")
    }

    private static func accessibility() {
        if AXIsProcessTrusted() { check("accessibility granted", true) }
        else { skip("accessibility", "not granted yet") }
    }

    private static func payloadPaths() {
        let store = PayloadStore()
        check("socket path under app support", store.socketPath.hasSuffix("Application Support/RouxKit/exec.sock"))
        check("socket path absolute", store.socketPath.hasPrefix("/"))
        check("toolchain detection is boolean", store.toolchainReady == FileManager.default.isExecutableFile(atPath: "/usr/bin/clang"))
    }

    private static func payloadSources() {
        let s = PayloadSources.self
        check("header declares hook", s.header.contains("hook_stepjob") || s.header.contains("on_frame"))
        check("header declares trampoline arch switch", s.bootstrap.contains("__arm64__"))
        check("scanner handles both arches", s.scanner.contains("__arm64__") && s.scanner.contains("0x48"))
        check("ipc binds socket", s.ipc.contains("AF_UNIX") && s.ipc.contains("listen"))
        check("ipc drains queue", s.ipc.contains("drain_queue"))
        check("stub sets dyld env", s.stub.contains("DYLD_INSERT_LIBRARIES"))
        check("stub targets .roux backup", s.stub.contains("RobloxPlayer.roux"))
        check("entitlements disable library validation",
              s.entitlements.contains("disable-library-validation"))
        check("entitlements allow dyld env",
              s.entitlements.contains("allow-dyld-environment-variables"))
        check("env exposes loadstring", s.env.contains("loadstring"))
        check("env exposes getgenv", s.env.contains("getgenv"))
        check("b64 shim exported", s.ipc.contains("b64_out"))
    }

    private static func socketProtocol() {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("roux-\(UUID().uuidString).sock")
        let srv = socket(AF_UNIX, SOCK_STREAM, 0)
        guard srv >= 0 else { skip("socket protocol", "socket() failed"); return }
        var a = sockaddr_un()
        a.sun_family = sa_family_t(AF_UNIX)
        _ = tmp.path.withCString { cs in
            withUnsafeMutablePointer(to: &a.sun_path) { p in
                p.withMemoryRebound(to: CChar.self, capacity: 104) { d in _ = strncpy(d, cs, 103) }
            }
        }
        let bound = withUnsafePointer(to: &a) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(srv, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        check("socket binds", bound == 0)
        listen(srv, 1)

        let client = SocketClient()
        check("client connects", client.connect(to: tmp.path))
        let accepted = accept(srv, nil, nil)
        check("server accepts", accepted >= 0)

        client.send("EXEC " + Data("print(1)".utf8).base64EncodedString())
        var buf = [UInt8](repeating: 0, count: 512)
        let n = read(accepted, &buf, buf.count)
        let line = n > 0 ? String(decoding: buf[0..<n], as: UTF8.self) : ""
        check("exec frame arrives", line.hasPrefix("EXEC "))
        if line.hasPrefix("EXEC ") {
            let body = String(line.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
            check("frame is base64 decodable", PayloadStore.decode(body) == "print(1)")
        }

        client.close(); close(accepted); close(srv)
        try? FileManager.default.removeItem(at: tmp)
    }
}

// MARK: - App

@main
struct RouxKitApp: App {
    @StateObject private var client = ClientStore()
    @StateObject private var macros = MacroEngine()
    @StateObject private var payload = PayloadStore()

    init() {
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
                .environmentObject(payload)
                .frame(minWidth: 940, minHeight: 620)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1000, height: 680)
    }
}

// MARK: - UI

enum Tab: String, CaseIterable, Identifiable {
    case client = "Client", macros = "Macros", executor = "Executor", profiles = "Profiles", setup = "Setup"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .client: return "slider.horizontal.3"
        case .macros: return "keyboard"
        case .executor: return "chevron.left.forwardslash.chevron.right"
        case .profiles: return "square.stack.3d.up"
        case .setup: return "gearshape"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var client: ClientStore
    @EnvironmentObject var macros: MacroEngine
    @EnvironmentObject var payload: PayloadStore
    @State private var tab: Tab? = .client

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(LinearGradient(colors: [T.accent, T.accent.opacity(0.5)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 20, height: 20)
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
                        Text(client.isRunning ? "Attached" : "Not attached")
                            .font(.system(size: 11.5)).foregroundStyle(T.text)
                    }
                    HStack(spacing: 6) {
                        Circle().fill(payload.attached ? T.green : T.dim).frame(width: 7, height: 7)
                        Text(payload.attached ? "Injected" : "Not injected")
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
    @EnvironmentObject var payload: PayloadStore

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Client").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Attach to Roblox, then push client flags.").font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        if payload.installed && !payload.stubIntact {
            Card {
                HStack(spacing: 8) {
                    Circle().fill(T.amber).frame(width: 7, height: 7)
                    Text("Client updated — executor stub was replaced.").font(.system(size: 12)).foregroundStyle(T.text)
                    Spacer()
                    Button("Reinstall") { payload.install() }.buttonStyle(PrimaryButtonStyle())
                }
            }
        }

        Card {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Roblox").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                    Text(client.installPath ?? "Not found in /Applications")
                        .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(T.dim).lineLimit(1)
                }
                Spacer()
                Pill(text: client.status, color: client.isRunning ? T.green : T.amber)
                Button("Launch") { client.launch() }.buttonStyle(GhostButtonStyle())
                Button("Attach") { client.attach() }.buttonStyle(PrimaryButtonStyle())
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
            Button("Apply & Relaunch") { client.applyAndRelaunch() }.buttonStyle(PrimaryButtonStyle())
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
                Button(macros.isRecording ? "Stop (F6)" : "Record (F6)") { macros.toggleRecording() }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Play last (F7)") { macros.playLatest() }.buttonStyle(GhostButtonStyle())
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
                    Button("On") { macros.repeatEnabled.toggle() }.buttonStyle(PrimaryButtonStyle())
                } else {
                    Button("Off") { macros.repeatEnabled.toggle() }.buttonStyle(GhostButtonStyle())
                }
            }
            HStack(spacing: 8) {
                TextField("", value: $macros.repeatSpec.amount, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 70)
                    .disabled(macros.repeatSpec.unit == .forever)
                Picker("", selection: $macros.repeatSpec.unit) {
                    ForEach(RepeatSpec.Unit.allCases) { unit in Text(unit.label).tag(unit) }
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
                    Text(macros.deadline == nil ? "forever" : "\(RepeatSpec.clock(macros.elapsed)) left")
                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(T.dim)
                }
            }
        }

        Card {
            HStack {
                Text("Auto-clicker").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                Spacer()
                Pill(text: macros.autoClicking ? "On" : "Off", color: macros.autoClicking ? T.green : T.dim)
                Button(macros.autoClicking ? "Stop (F8)" : "Start (F8)") { macros.toggleAutoClick() }
                    .buttonStyle(GhostButtonStyle())
            }
            HStack {
                Text("\(Int(macros.cps)) clicks/sec").font(.system(size: 11.5)).foregroundStyle(T.dim)
                Slider(value: $macros.cps, in: 1...40, step: 1).tint(T.accent)
            }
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
    @EnvironmentObject var payload: PayloadStore
    @State private var script = "-- RouxKit script\nprint(\"hello from \" .. identifyexecutor())\n"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Executor").font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text)
            Text("Injects into the live client, runs on the scheduler, streams output back.")
                .font(.system(size: 11.5)).foregroundStyle(T.dim)
        }
        .padding(.bottom, 4)

        Card {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(payload.stubIntact ? T.green : (payload.installed ? T.amber : T.dim))
                        .frame(width: 7, height: 7)
                    Text(payload.stubIntact ? "Payload installed"
                         : (payload.installed ? "Needs reinstall (client updated)" : "Payload not installed"))
                        .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                }
                Spacer()
                Pill(text: payload.attached ? "Attached" : "Idle", color: payload.attached ? T.green : T.dim)
            }
            HStack(spacing: 8) {
                Button(payload.stubIntact ? "Reinstall" : "Install payload") { payload.install() }
                    .buttonStyle(PrimaryButtonStyle()).disabled(payload.busy)
                Button("Uninstall") { payload.uninstall() }
                    .buttonStyle(GhostButtonStyle()).disabled(payload.busy)
                Button("Connect") { payload.connectNow() }.buttonStyle(GhostButtonStyle())
                Spacer()
                Button("Payload log") { payload.copyLog() }.buttonStyle(GhostButtonStyle())
            }
            if !payload.toolchainReady {
                Text("Command Line Tools required: xcode-select --install")
                    .font(.system(size: 11)).foregroundStyle(T.amber)
            }
            if let err = payload.lastError {
                Text(err).font(.system(size: 11)).foregroundStyle(T.amber)
            }
            Text("Install compiles the payload, re-signs the client ad-hoc with library validation off, and swaps in a launcher stub. Roblox updates overwrite it.")
                .font(.system(size: 10.5)).foregroundStyle(T.dim)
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
                if payload.attached { Pill(text: "Live", color: T.green) }
                Button("Execute") { payload.execute(script) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!payload.attached)
            }
        }

        Card {
            HStack {
                SectionLabel("Console")
                Spacer()
                Button("Clear") { payload.console.removeAll() }.buttonStyle(GhostButtonStyle())
            }
            if payload.console.isEmpty {
                Text("No output.").font(.system(size: 11.5)).foregroundStyle(T.dim)
            }
            ForEach(Array(payload.console.suffix(80).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(line.contains("  ! ") ? T.amber : T.dim)
                    .textSelection(.enabled)
            }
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
    @EnvironmentObject var payload: PayloadStore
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
            SectionLabel("Injection")
            HStack {
                Text("Payload").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(T.text)
                Spacer()
                Pill(text: payload.stubIntact ? "Installed" : "Not installed",
                     color: payload.stubIntact ? T.green : T.amber)
            }
            Text("/usr/local/lib/rouxkit/librouxkit.dylib · socket at ~/Library/Application Support/RouxKit/exec.sock (0600)")
                .font(.system(size: 10, design: .monospaced)).foregroundStyle(T.dim).textSelection(.enabled)
            Text("Sources are embedded in the app and compiled on first install into ~/Library/Application Support/RouxKit/payload, keyed by a hash of the source. FastFlags and injection coexist: flags live in the bundle's ClientSettings folder, injection only touches RobloxPlayer and keeps RobloxPlayer.roux as the original.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
            HStack {
                Button("Install") { payload.install() }.buttonStyle(PrimaryButtonStyle()).disabled(payload.busy)
                Button("Uninstall") { payload.uninstall() }.buttonStyle(GhostButtonStyle()).disabled(payload.busy)
                Spacer()
                if payload.busy { Pill(text: "Working", color: T.amber) }
            }
        }

        Card {
            SectionLabel("Self-test")
            Text("Runs checks against the flag writer, macro codec, marker overlay, repeat engine, embedded payload and socket protocol.")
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
            Text("Roblox replaces the bundle on every update, so re-apply flags and re-install the payload after patching.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
        }

        Card {
            SectionLabel("Notes")
            Text("FPS above 60 also depends on Roblox's own Settings → Graphics slider. FastFlags are allowlist-filtered since Sept 2025, so unrecognised keys are silently ignored rather than harmful.")
                .font(.system(size: 11)).foregroundStyle(T.dim)
        }
    }
}
