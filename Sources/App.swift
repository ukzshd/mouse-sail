import SwiftUI
import ApplicationServices
import ServiceManagement

func tr(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

final class Controller: NSObject, NSApplicationDelegate, ObservableObject {
    let engine = Engine()
    @Published var options: Options = {
        if CommandLine.arguments.contains("--preview") { return Options() }
        guard let data = UserDefaults.standard.data(forKey:"options"),
              let o = try? JSONDecoder().decode(Options.self,from:data) else { return Options() }
        return o
    }() {
        didSet {
            engine.options = options
            UserDefaults.standard.set(try? JSONEncoder().encode(options),forKey:"options")
        }
    }
    @Published var active = false
    @Published var conflict = false
    @Published var trusted = false
    @Published var error = ""
    @Published var login = !CommandLine.arguments.contains("--preview") && SMAppService.mainApp.status == .enabled
    private var timer: Timer?
    private var item: NSStatusItem?
    private var window: NSWindow?
    private let actionItem = NSMenuItem(title:tr("Enable"), action:#selector(toggle), keyEquivalent:"")
    private var wanted = UserDefaults.standard.bool(forKey:"enabled")

    func applicationDidFinishLaunching(_ notification: Notification) {
        engine.options = options
        refresh()
        timer = .scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.refresh() }
        let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item = status
        status.button?.image = NSImage(systemSymbolName:"computermouse",accessibilityDescription:"MouseSail")
        let menu = NSMenu()
        menu.addItem(withTitle:tr("Settings…"),action:#selector(showSettings),keyEquivalent:",").target = self
        actionItem.target = self
        menu.addItem(actionItem)
        menu.addItem(.separator())
        menu.addItem(withTitle:tr("Quit MouseSail"),action:#selector(quit),keyEquivalent:"q").target = self
        status.menu = menu
        updateMenu()
        // Login launches stay in the menu bar. An explicit reopen shows settings.
        if CommandLine.arguments.contains("--settings") || !UserDefaults.standard.bool(forKey: "onboarded") {
            showSettings()
            UserDefaults.standard.set(true, forKey: "onboarded")
        }
    }
    private func updateMenu() {
        let title = conflict ? tr("Resolve Conflict…") : !trusted ? tr("Grant Access…") : active ? tr("Pause") : tr("Enable")
        if actionItem.title != title { actionItem.title = title }
        let state = conflict ? tr("Mac Mouse Fix is active") : !trusted ? tr("Accessibility access required") : active ? tr("Enabled") : tr("Paused")
        item?.button?.toolTip = "MouseSail · " + state
    }
    func applicationWillTerminate(_ notification: Notification) { engine.stop() }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool) -> Bool {
        showSettings()
        return true
    }
    @objc func showSettings() {
        if window == nil {
            let w = NSWindow(contentViewController:NSHostingController(rootView:Panel(model:self)))
            w.title = "MouseSail"
            w.styleMask = [.titled,.closable,.miniaturizable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func toggle() {
        if conflict { showSettings(); return }
        if !trusted {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
            NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            return
        }
        wanted = !active
        error = ""
        UserDefaults.standard.set(wanted,forKey:"enabled")
        refresh()
    }
    func refresh() {
        defer { updateMenu() }
        let busy = !NSRunningApplication.runningApplications(withBundleIdentifier:"com.nuebling.mac-mouse-fix.helper").isEmpty
        let permission = AXIsProcessTrusted()
        if busy != conflict { conflict = busy }
        if permission != trusted { trusted = permission }
        if busy || !permission || !wanted {
            if active { engine.stop(); active = false }
        } else if !active {
            if engine.start() { active = true }
            else {
                wanted = false
                UserDefaults.standard.set(false,forKey:"enabled")
                error = tr("Check Accessibility access and reopen MouseSail.")
            }
        }
    }
    func changeLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            login = SMAppService.mainApp.status == .enabled
            error = on && !login ? tr("Allow MouseSail in System Settings → Login Items.") : ""
        } catch { self.error = error.localizedDescription }
    }
}

struct Panel: View {
    @ObservedObject var model: Controller
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width:58,height:58)
                VStack(alignment:.leading,spacing:4) {
                    Text("MouseSail").font(.title2.bold())
                    HStack(spacing:5) {
                        Circle().fill(model.active ? Color.green : .orange).frame(width:7,height:7)
                        Text(model.active ? tr("Enabled") : model.conflict ? tr("Mac Mouse Fix is active") : model.trusted ? tr("Paused") : tr("Accessibility access required"))
                            .foregroundStyle(.secondary).font(.callout)
                    }
                }
                Spacer()
                if model.conflict {
                    Button(tr("Open Mac Mouse Fix")) {
                        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.nuebling.mac-mouse-fix") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                } else {
                    Button(model.active ? tr("Pause") : model.trusted ? tr("Enable") : tr("Grant Access"),action:model.toggle)
                        .buttonStyle(.borderedProminent)
                }
            }.padding(.horizontal,22).padding(.top,18)
            VStack(alignment:.leading,spacing:14) {
                if model.conflict {
                    GroupBox {
                        Label(tr("Turn off Mac Mouse Fix first to avoid processing mouse events twice."),systemImage:"exclamationmark.triangle")
                            .font(.callout)
                    }
                }
                GroupBox(tr("Side buttons")) {
                  VStack(spacing:12) {
                    row(tr("Button 4"), $model.options.click4, $model.options.drag4)
                    row(tr("Button 5"), $model.options.click5, $model.options.drag5)
                    Divider()
                    HStack {
                        Text(tr("Drag direction"))
                        Spacer()
                        directionPicker(tr("Button 4"), 3, $model.options.direction4)
                        directionPicker(tr("Button 5"), 4, $model.options.direction5)
                    }
                    Text(tr("Auto reverses scrolling with the wheel and keeps desktop gestures unchanged."))
                        .font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
                    slider(tr("Drag sensitivity"),$model.options.sensitivity)
                  }.padding(8)
                }
                GroupBox(tr("Scroll wheel")) {
                  VStack(spacing:12) {
                    HStack { Text(tr("Reverse wheel direction")); Spacer(); Toggle("",isOn:$model.options.reverse).labelsHidden() }
                    HStack { Text(tr("Smooth scrolling")); Spacer(); Toggle("",isOn:$model.options.smooth).labelsHidden() }
                    slider(tr("Scroll speed"),$model.options.speed)
                  }.padding(8)
                }
                GroupBox {
                  VStack(spacing:8) {
                    HStack { Text(tr("Open at login")); Spacer(); Toggle("",isOn:Binding(get:{model.login},set:model.changeLogin)).labelsHidden() }
                    if dockReady() == 0 { Text(tr("Desktop gestures are unavailable on this system.")).foregroundStyle(.orange) }
                    if !model.error.isEmpty { Text(model.error).foregroundStyle(.red) }
                  }.padding(8)
                }
            }.toggleStyle(.switch).padding(20)
            Spacer(minLength:0)
            Divider()
            HStack {
                Text(tr("Reopen settings from the menu bar.")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(tr("Quit MouseSail"),action:model.quit)
            }.padding(.horizontal,20).padding(.vertical,12)
        }.frame(width:560).background(Color(nsColor:.windowBackgroundColor))
    }
    func directionPicker(_ label:String, _ button:Int64, _ value:Binding<DragDirection?>) -> some View {
        Picker(label, selection: Binding(get: { model.options.direction(for:button) },
                                         set: { value.wrappedValue = $0 })) {
            ForEach(DragDirection.allCases,id: \.self) { Text(tr($0.rawValue)).tag($0) }
        }.frame(width:186)
    }
    func row(_ label:String,_ click:Binding<Click>,_ drag:Binding<Drag>) -> some View {
        HStack {
            Text(label).fontWeight(.medium)
            Spacer()
            Picker(tr("Click"),selection:click) {
                ForEach(Click.allCases,id:\.self) { Text(tr($0.rawValue)).tag($0) }
            }.frame(width:142)
            Picker(tr("Drag"),selection:drag) {
                ForEach(Drag.allCases,id:\.self) { Text(tr($0.rawValue)).tag($0) }
            }.frame(width:245)
        }
    }
    func slider(_ label:String,_ value:Binding<Double>) -> some View {
        HStack {
            Text(label)
            Spacer()
            Slider(value:value,in:0.5...2.5,step:0.1).frame(width:185)
            Text(String(format:"%.1f×",value.wrappedValue)).monospacedDigit().frame(width:44)
        }
    }
}

@main enum MouseSail {
    static func main() {
        if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--preview" { preview(CommandLine.arguments[2]); return }
        if CommandLine.arguments.contains("--test") { tests(); return }
        let app = NSApplication.shared
        let delegate = Controller()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
