import AppKit
import CoreMIDI
import ApplicationServices

// Laptop keys -> notes (same layout as Ableton / MidiKeys):
//  W E   T Y U   O P        <- black keys
// A S D F G H J K L ; '     <- white keys (A = C)
let noteKeys: [Int: Int] = [0: 0, 13: 1, 1: 2, 14: 3, 2: 4, 3: 5, 17: 6, 5: 7, 16: 8, 4: 9, 32: 10, 38: 11,
                            40: 12, 31: 13, 37: 14, 35: 15, 41: 16, 39: 17]

let noteNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

/// Shared state for playing notes from the laptop keyboard (octave, loudness, which keys are down).
final class KeyPlayer: ObservableObject {
    static let shared = KeyPlayer()
    @Published var octave = 0
    @Published var velocity: UInt8 = 100
    @Published var pressed: Set<Int> = []   // 0...17 offsets, for the on-screen piano
    var held: [Int: UInt8] = [:]            // keycode or mouse id -> note
    var sustain = false

    var base: Int { 60 + octave * 12 }
    var octaveLabel: String { "C\(4 + octave)" }

    /// Returns true if the key was used (so it should not also type a letter).
    func handle(code: Int, down: Bool, rep: Bool, send: ([UInt8]) -> Void) -> Bool {
        if let off = noteKeys[code] {
            if down {
                if rep || held[code] != nil { return true }
                let n = UInt8(max(0, min(127, base + off)))
                held[code] = n
                pressed.insert(off)
                send([0x90, n, velocity])
            } else {
                if let n = held.removeValue(forKey: code) { send([0x80, n, 0]) }
                pressed.remove(off)
            }
            return true
        }
        switch code {
        case 6: if down && !rep { octave = max(-4, octave - 1) }; return true             // Z
        case 7: if down && !rep { octave = min(4, octave + 1) }; return true              // X
        case 8: if down { velocity = UInt8(max(10, Int(velocity) - 15)) }; return true    // C
        case 9: if down { velocity = UInt8(min(127, Int(velocity) + 15)) }; return true   // V
        case 49:                                                                          // Space = hold pedal
            if down && !rep && !sustain { sustain = true; send([0xB0, 64, 127]) }
            else if !down { sustain = false; send([0xB0, 64, 0]) }
            return true
        default: return false
        }
    }

    func mouse(off: Int, down: Bool, send: ([UInt8]) -> Void) {
        let id = 1000 + off
        if down {
            guard held[id] == nil else { return }
            let n = UInt8(max(0, min(127, base + off)))
            held[id] = n; pressed.insert(off); send([0x90, n, velocity])
        } else if let n = held.removeValue(forKey: id) {
            pressed.remove(off); send([0x80, n, 0])
        }
    }

    func allOff(send: ([UInt8]) -> Void) {
        for (_, n) in held { send([0x80, n, 0]) }
        held.removeAll(); pressed.removeAll()
        if sustain { sustain = false; send([0xB0, 64, 0]) }
        send([0xB0, 123, 0])
    }
}

/// "Play Keys": turns the laptop keyboard into a MIDI keyboard called "Gio Keys" that every
/// standalone synth and DAW can hear — and it keeps working when you click around in other windows.
final class GlobalKeys: ObservableObject {
    static let shared = GlobalKeys()
    @Published var on = false
    @Published var paused = false
    @Published var waitingForPermission = false
    var client = MIDIClientRef()
    var src = MIDIEndpointRef()
    var tap: CFMachPort?
    var pollTimer: Timer?

    init() {
        MIDIClientCreate("Gio Keys" as CFString, nil, nil, &client)
        MIDISourceCreate(client, "Gio Keys" as CFString, &src)
        MIDIObjectSetIntegerProperty(src, kMIDIPropertyUniqueID, 0x47694B31)
        _ = ensureTap(prompt: false)
    }

    func send(_ b: [UInt8]) {
        var pl = MIDIPacketList()
        let p = MIDIPacketListInit(&pl)
        _ = MIDIPacketListAdd(&pl, MemoryLayout<MIDIPacketList>.size, p, 0, b.count, b)
        MIDIReceived(src, &pl)
    }

    func ensureTap(prompt: Bool) -> Bool {
        if tap != nil { return true }
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        guard AXIsProcessTrustedWithOptions(opts) else { return false }
        let mask = CGEventMask((1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue))
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: mask, callback: keysTapCallback, userInfo: nil) else { return false }
        tap = t
        let rl = CFMachPortCreateRunLoopSource(nil, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), rl, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    func toggle() { setOn(!on) }

    func setOn(_ v: Bool) {
        if v && !ensureTap(prompt: true) {
            waitingForPermission = true
            AppDelegate.shared.updateBadge()
            pollTimer?.invalidate()
            var tries = 0
            pollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] t in
                guard let self else { return }
                tries += 1
                if self.ensureTap(prompt: false) { t.invalidate(); self.waitingForPermission = false; self.setOn(true) }
                else if tries > 120 { t.invalidate(); self.waitingForPermission = false; AppDelegate.shared.updateBadge() }
            }
            return
        }
        waitingForPermission = false
        on = v
        if !v { KeyPlayer.shared.allOff(send: send) }
        AppDelegate.shared.updateBadge()
    }
}

let keysTapCallback: CGEventTapCallBack = { _, type, event, _ in
    let k = GlobalKeys.shared
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let t = k.tap { CGEvent.tapEnable(tap: t, enable: true) }
        return Unmanaged.passUnretained(event)
    }
    let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
    let f = event.flags
    let down = type == .keyDown
    let rep = event.getIntegerValueField(.keyboardEventAutorepeat) != 0

    // Control + Option + K  = Play Keys on/off, from anywhere.
    if f.contains(.maskControl) && f.contains(.maskAlternate) && code == 40 {
        if down && !rep { k.toggle() }
        return nil
    }
    // The Synth Player window handles its own keys.
    if AppDelegate.shared.playerIsKey { return Unmanaged.passUnretained(event) }
    guard k.on && !k.paused else { return Unmanaged.passUnretained(event) }
    if f.contains(.maskCommand) || f.contains(.maskControl) || f.contains(.maskAlternate) { return Unmanaged.passUnretained(event) }
    if code == 53 { if down { k.setOn(false) }; return nil }   // Esc = off
    if KeyPlayer.shared.handle(code: code, down: down, rep: rep, send: k.send) { return nil }
    // Swallow other letters so they don't fire shortcuts by accident; let Return/Tab/Delete/arrows through.
    if code < 51 && code != 36 && code != 48 { return nil }
    return Unmanaged.passUnretained(event)
}
