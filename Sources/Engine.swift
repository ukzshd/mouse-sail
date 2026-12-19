import Cocoa

enum Click: String, CaseIterable, Codable {
    case paste = "Paste", copy = "Copy", back = "Back", forward = "Forward", off = "None"
    var key: CGKeyCode? {
        switch self {
        case .paste: return 9
        case .copy: return 8
        case .back: return 33
        case .forward: return 30
        case .off: return nil
        }
    }
}
enum Drag: String, CaseIterable, Codable {
    case scroll = "Scroll & Navigate", spaces = "Spaces & Mission Control", off = "None"
}
enum DragDirection: String, Codable, CaseIterable {
    case automatic = "Auto", linked = "Follow Wheel", normal = "Normal", inverted = "Reverse"
}
struct Options: Codable {
    // Unset directions follow the assigned action.
    var direction4: DragDirection?
    var direction5: DragDirection?
    func direction(for button: Int64) -> DragDirection {
        (button == 3 ? direction4 : direction5) ?? .automatic
    }
    func dragScale(for button: Int64) -> Double {
        let mode = direction(for:button)
        let action = button == 3 ? drag4 : drag5
        let linked = mode == .linked || (mode == .automatic && action == .scroll)
        let flip = mode == .inverted || (linked && reverse)
        return flip ? -sensitivity : sensitivity
    }
    var click4 = Click.paste, click5 = Click.copy
    var drag4 = Drag.scroll, drag5 = Drag.spaces
    var reverse = true, smooth = false
    var speed = 1.0, sensitivity = 1.0
}

struct Press {
    let button: Int64
    let click: Click
    let drag: Drag
    var scale = 1.0
    var x = 0.0, y = 0.0
    var axis: Int32 = 0
    var began = false

    mutating func move(_ dx: Double, _ dy: Double) -> (Double, Double)? {
        guard drag != .off else { return nil }
        if axis != 0 { return (dx,dy) }
        x += dx
        y += dy
        guard max(abs(x),abs(y)) >= 7 else { return nil }
        axis = abs(x) >= abs(y) ? 1 : 2
        return (x,y)
    }
}

final class Engine {
    // Tests capture outputs here without sending events to the active desktop.
    var capture: ((String, Int32, Double, Double) -> Void)?
    var options = Options()
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var press: Press?
    private var timer: Timer?
    private var remaining = 0.0
    private var wheelFlags = CGEventFlags()
    private var generation = 0
    private let marker: Int64 = 0x444f544d
    var running: Bool { tap != nil }

    func start() -> Bool {
        if running { return true }
        let types: [CGEventType] = [.otherMouseDown,.otherMouseUp,.otherMouseDragged,.mouseMoved,.scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _,type,event,context in
                let engine = Unmanaged<Engine>.fromOpaque(context!).takeUnretainedValue()
                return engine.consume(type,event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }
    func stop() {
        finish(cancel: true)
        stopWheel()
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(),source,.commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
    }
    func consume(_ type: CGEventType, _ e: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            finish(cancel: true)
            stopWheel()
            if let tap { CGEvent.tapEnable(tap:tap,enable:true) }
            return false
        }
        if e.getIntegerValueField(.eventSourceUserData) == marker { return false }
        if type == .scrollWheel { return wheel(e) }
        let b = e.getIntegerValueField(.mouseEventButtonNumber)
        switch type {
        case .otherMouseDown:
            guard press == nil, b == 3 || b == 4 else { return false }
            let click = b == 3 ? options.click4 : options.click5
            let drag = b == 3 ? options.drag4 : options.drag5
            if click == .off && drag == .off { return false }
            stopWheel()
            generation += 1
            press = Press(button:b,click:click,drag:drag,scale:options.dragScale(for:b))
            return true
        case .otherMouseUp:
            guard press?.button == b else { return false }
            finish(cancel:false)
            return true
        case .otherMouseDragged, .mouseMoved:
            guard var p = press, type == .mouseMoved || b == p.button else { return false }
            let dx = e.getDoubleValueField(.mouseEventDeltaX)
            let dy = e.getDoubleValueField(.mouseEventDeltaY)
            if let (x,y) = p.move(dx,dy) {
                let phase: Int32 = p.began ? 2 : 1
                p.began = true
                if p.drag == .scroll {
                    pixels(x * p.scale,-y * p.scale,phase,[])
                } else {
                    let width = NSScreen.main?.frame.width ?? 1440
                    sendDock((p.axis == 1 ? -x : y) * 1.5 * p.scale / (width+63),p.axis,phase)
                }
            }
            press = p
            return p.drag != .off
        default: return false
        }
    }
    private func sendDock(_ delta: Double, _ axis: Int32, _ phase: Int32) {
        if let capture { capture("dock-\(axis)",phase,delta,0); return }
        dockGesture(delta,axis,phase)
    }
    private func finish(cancel: Bool) {
        guard let p = press else { return }
        press = nil
        if !p.began {
            if !cancel, let key = p.click.key {
                if let capture { capture("key",Int32(key),0,0); return }
                for down in [true,false] {
                    let e = CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:down)
                    e?.flags = .maskCommand
                    e?.post(tap:.cghidEventTap)
                }
            }
        } else if p.drag == .scroll {
            pixels(0,0,cancel ? 8 : 4,[])
        } else {
            sendDock(0,p.axis,cancel ? 8 : 4)
            // Retry the end event under load, unless another gesture has begun.
            if !cancel {
                let current = generation
                DispatchQueue.main.asyncAfter(deadline:.now()+0.2) { [weak self] in
                    if self?.generation == current { self?.sendDock(0,p.axis,4) }
                }
            }
        }
    }
    private func pixels(_ x: Double,_ y: Double,_ phase: Int32,_ flags: CGEventFlags) {
        if let capture { capture("scroll",phase,x,y); return }
        guard let e = CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:2,
                              wheel1:Int32(clamping:Int(y.rounded())),wheel2:Int32(clamping:Int(x.rounded())),wheel3:0) else { return }
        e.flags = flags
        e.setIntegerValueField(.eventSourceUserData,value:marker)
        e.setIntegerValueField(.scrollWheelEventIsContinuous,value:1)
        e.setIntegerValueField(.scrollWheelEventScrollPhase,value:Int64(phase))
        e.post(tap:.cghidEventTap)
        if phase != 0 { scrollGesture(x,y,phase) }
    }
    private func stopWheel() {
        timer?.invalidate()
        timer = nil
        remaining = 0
    }
    private func wheel(_ e: CGEvent) -> Bool {
        guard e.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else { stopWheel(); return false }
        let factor = options.speed * (options.reverse ? -1 : 1)
        let lines = e.getDoubleValueField(.scrollWheelEventDeltaAxis1)
        if options.smooth && lines != 0 && e.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 0 {
            if remaining * lines * factor < 0 || wheelFlags != e.flags { stopWheel() }
            wheelFlags = e.flags
            remaining += lines * factor * 40
            if timer == nil {
                let t = Timer(timeInterval:1/120,repeats:true) { [weak self] _ in self?.tick() }
                timer = t
                RunLoop.main.add(t, forMode:.common)
            }
            return true
        }
        if factor != 1 {
            // Writing line deltas also recalculates point and fixed-point deltas.
            // Snapshot both axes before the first write, including fractional lines.
            let fields: [CGEventField] = [
                .scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
                .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
                .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2
            ]
            let original = fields.map { e.getIntegerValueField($0) }
            for (field, raw) in zip(fields, original) {
                let scaled = Double(raw) * factor
                let rounded = scaled.rounded(.toNearestOrAwayFromZero)
                e.setIntegerValueField(field, value: Int64(rounded))
            }
        }
        return false
    }
    private func tick() {
        let step = abs(remaining) < 5 ? remaining.rounded() : (remaining * 0.21).rounded()
        if step == 0 { stopWheel(); return }
        remaining -= step
        pixels(0,step,0,wheelFlags)
        if abs(remaining) < 0.5 { stopWheel() }
    }
}
