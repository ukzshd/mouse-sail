import SwiftUI
import Cocoa

func tests() {
    var p = Press(button:3, click:.paste, drag:.scroll)
    verify(p.move(3,2) == nil && p.move(-2,1) == nil && p.axis == 0)
    verify(p.move(6,1)?.0 == 7 && p.axis == 1)
    verify(p.move(0,-40)?.1 == -40 && p.axis == 1)
    var q = Press(button:4, click:.copy, drag:.spaces)
    verify(q.move(1,-8)?.1 == -8 && q.axis == 2)
    let engine = Engine()
    let e = CGEvent(mouseEventSource:nil,mouseType:.otherMouseDown,mouseCursorPosition:.zero,mouseButton:.center)!
    e.setIntegerValueField(.mouseEventButtonNumber,value:2)
    verify(!engine.consume(.otherMouseDown,e))
    e.setIntegerValueField(.mouseEventButtonNumber,value:3)
    verify(engine.consume(.otherMouseDown,e))
    engine.stop() // cancel before the click, without injecting any input
    verify(!engine.consume(.otherMouseUp,e))
    var log = [String]()
    engine.capture = { kind, phase, _, _ in log.append("\(kind):\(phase)") }
    verify(engine.consume(.otherMouseDown,e))
    verify(engine.consume(.otherMouseUp,e))
    verify(log == ["key:9"])
    for button: Int64 in [3,4] {
        log.removeAll()
        e.setIntegerValueField(.mouseEventButtonNumber,value:button)
        verify(engine.consume(.otherMouseDown,e))
        e.setIntegerValueField(.mouseEventDeltaX,value:12)
        verify(engine.consume(.otherMouseDragged,e))
        verify(engine.consume(.otherMouseDragged,e))
        verify(engine.consume(.otherMouseUp,e))
        let kind = button == 3 ? "scroll" : "dock-1"
        verify(log == [1,2,4].map { "\(kind):\($0)" })
    }
    let legacy = #"{"drag4":"Spaces & Mission Control","drag5":"Scroll & Navigate","smooth":false,"click4":"Paste","reverse":true,"speed":1,"sensitivity":1,"click5":"Copy"}"#
    engine.options = try! JSONDecoder().decode(Options.self, from:Data(legacy.utf8))
    verify(engine.options.drag4 == .spaces && engine.options.drag5 == .scroll)
    func motion(_ button:Int64, _ dx:Int64, _ dy:Int64, reverse:Bool) -> [Double] {
        engine.options.reverse = reverse
        var values = [Double]()
        engine.capture = { _, phase, x, y in
            if phase == 1 || phase == 2 { values += [x,y] }
        }
        e.setIntegerValueField(.mouseEventButtonNumber,value:button)
        e.setIntegerValueField(.mouseEventDeltaX,value:dx)
        e.setIntegerValueField(.mouseEventDeltaY,value:dy)
        verify(engine.consume(.otherMouseDown,e))
        verify(engine.consume(.otherMouseDragged,e))
        verify(engine.consume(.otherMouseDragged,e))
        verify(engine.consume(.otherMouseUp,e))
        verify(values.count == 4 && values.contains { $0 != 0 })
        return values
    }
    for swapped in [false,true] {
        engine.options.drag4 = swapped ? .scroll : .spaces
        engine.options.drag5 = swapped ? .spaces : .scroll
        for (x,y): (Int64,Int64) in [(12,0),(0,-12)] {
            let scroll: Int64 = swapped ? 3 : 4
            let spaces: Int64 = swapped ? 4 : 3
            let baseline = motion(scroll,x,y,reverse:false)
            verify(motion(scroll,x,y,reverse:true) == baseline.map { -$0 })
            verify(motion(spaces,x,y,reverse:true) == motion(spaces,x,y,reverse:false))
        }
    }
    for drag in [Drag.spaces,.scroll] {
        engine.options.drag4 = drag
        engine.options.drag5 = drag
        for (x,y): (Int64,Int64) in [(12,0),(0,-12)] {
            let original = motion(3,x,y,reverse:false)
            engine.options.direction4 = .linked
            engine.options.direction5 = .normal
            verify(motion(3,x,y,reverse:true) == original.map { -$0 })
            verify(motion(4,x,y,reverse:true) == original)
            engine.options.direction4 = .normal
            engine.options.direction5 = .inverted
            verify(motion(3,x,y,reverse:true) == original)
            verify(motion(4,x,y,reverse:false) == original.map { -$0 })
            engine.options.direction4 = nil
            engine.options.direction5 = nil
        }
    }
    engine.options = Options()
    // Check what an AppKit consumer sees, not just the line delta.
    let fields: [CGEventField] = [
        .scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
        .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
        .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2
    ]
    for reverse in [true,false] {
        for speed in [0.5,1.0,2.0] {
            engine.options.reverse = reverse
            engine.options.speed = speed
            for lines: Int32 in [-2,-1,1,2] {
                let wheel = CGEvent(scrollWheelEvent2Source:nil,units:.line,wheelCount:2,wheel1:lines,wheel2:-lines,wheel3:0)!
                let original = fields.map { wheel.getIntegerValueField($0) }
                let factor = reverse ? -speed : speed
                verify(!engine.consume(.scrollWheel,wheel))
                verify(fields.map { wheel.getIntegerValueField($0) } == original.map { Int64((Double($0)*factor).rounded()) })
                let appEvent = NSEvent(cgEvent:wheel)!
                verify(appEvent.scrollingDeltaY == Double(lines)*factor)
                verify(appEvent.scrollingDeltaX == -Double(lines)*factor)
            }
        }
    }
    engine.options = Options()
    let wheel = CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:1,wheel1:12,wheel2:0,wheel3:0)!
    wheel.setIntegerValueField(.scrollWheelEventIsContinuous,value:1)
    let before = fields.map { wheel.getIntegerValueField($0) }
    verify(!engine.consume(.scrollWheel,wheel))
    verify(fields.map { wheel.getIntegerValueField($0) } == before)
    verify(checkBridge() == 1)
    print("PASS: legacy settings, linked and independent drag directions, click, both gesture sequences, drag threshold, axis lock, middle button, cancel, wheel, continuous scroll, HID round trip")
}

private func verify(_ result: Bool, line: Int = #line) {
    if !result {
        FileHandle.standardError.write(Data("Test failed on line \(line)\n".utf8))
        exit(1)
    }
}

// Render the actual settings view without installing an event tap or asking for access.
func preview(_ path: String) {
    _ = NSApplication.shared
    let model = Controller()
    model.conflict = false
    let view = NSHostingView(rootView:Panel(model:model))
    view.frame = CGRect(origin:.zero,size:view.fittingSize)
    let window = NSWindow(contentRect:view.frame,styleMask:.borderless,backing:.buffered,defer:false)
    window.contentView = view
    view.layoutSubtreeIfNeeded()
    let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
    view.cacheDisplay(in:view.bounds,to:rep)
    try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path))
    print("Conflict detected:",model.conflict)
}
