import AppKit
import IOKit.ps
import ServiceManagement
import WebKit

let turkish = Locale.preferredLanguages.first?.hasPrefix("tr") ?? false
func say(_ en: String, _ tr: String) -> String { turkish ? tr : en }

final class Scene: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
  let window: NSWindow, web: WKWebView, html: String, changed: () -> Void
  var up = false
  init(screen: NSScreen, html: String, changed: @escaping () -> Void) {
    self.html = html; self.changed = changed
    window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
    web = WKWebView(frame: NSRect(origin: .zero, size: screen.frame.size))
    super.init()
    web.configuration.userContentController.add(self, name: "host")
    web.navigationDelegate = self; web.autoresizingMask = [.width, .height]
    window.isReleasedWhenClosed = false
    window.title = "Vinterdal"
    window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)   // above the wallpaper, below the icons
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
    window.ignoresMouseEvents = true; window.hasShadow = false; window.backgroundColor = .clear; window.isOpaque = false
    window.contentView = web
    window.setFrame(screen.frame, display: false)
    load()
  }
  func load() { up = false; window.orderOut(nil); window.alphaValue = 0; window.orderFrontRegardless(); web.loadHTMLString(html, baseURL: URL(string: "https://vinterdal.invalid/")!) }
  func retry() { up = false; window.alphaValue = 0; DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.load() } }
  func close() { web.configuration.userContentController.removeAllScriptMessageHandlers(); window.close() }
  func js(_ s: String) { if up { web.evaluateJavaScript(s) } }
  func webViewWebContentProcessDidTerminate(_ w: WKWebView) { NSLog("web process ended"); retry() }
  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
    let s = m.body as? String ?? ""; NSLog("%@", s)
    if s == "up" { up = true; changed(); DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.window.animator().alphaValue = 1 } }
    if s.hasPrefix("lost") { retry() }
  }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
  var scenes: [Scene] = [], away = false, wasOnBattery = false, ticks: (Double, Double) = (0, 0), rebuild: DispatchWorkItem?
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength), store = UserDefaults.standard
  let html = try! String(contentsOf: Bundle.main.url(forResource: "page", withExtension: "html")!, encoding: .utf8)
  let skies = [(say("Automatic", "Otomatik"), ""), (say("Clear", "Açık"), "clear"), (say("Powder", "Toz kar"), "powder"), (say("Big slow flakes", "İri, yavaş taneler"), "flakes"), (say("Steady snow", "Sürekli kar"), "steady"), (say("Flurry", "Tipi"), "flurry")]

  func applicationDidFinishLaunching(_ n: Notification) {
    item.button?.image = NSImage(systemSymbolName: "snowflake", accessibilityDescription: "Vinterdal")
    let menu = NSMenu(); menu.delegate = self; item.menu = menu
    if !store.bool(forKey: "asked") { store.set(true, forKey: "asked"); do { try SMAppService.mainApp.register() } catch { NSLog("login item: %@", "\(error)") } }
    let nc = NotificationCenter.default, ws = NSWorkspace.shared.notificationCenter, dc = DistributedNotificationCenter.default()
    nc.addObserver(self, selector: #selector(screens), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    nc.addObserver(self, selector: #selector(apply), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
    nc.addObserver(self, selector: #selector(powerChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)
    ws.addObserver(self, selector: #selector(leave), name: NSWorkspace.screensDidSleepNotification, object: nil)
    ws.addObserver(self, selector: #selector(comeBack), name: NSWorkspace.screensDidWakeNotification, object: nil)
    dc.addObserver(self, selector: #selector(leave), name: .init("com.apple.screenIsLocked"), object: nil)
    dc.addObserver(self, selector: #selector(comeBack), name: .init("com.apple.screenIsUnlocked"), object: nil)
    build()
    let beat = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.beat() }; beat.tolerance = 3
  }
  func build() { scenes.forEach { $0.close() }; scenes = NSScreen.screens.map { Scene(screen: $0, html: html) { [weak self] in self?.apply(); self?.sendWeather() } } }
  @objc func screens() {   // several notices come at once, and some change nothing
    rebuild?.cancel(); let w = DispatchWorkItem { [weak self] in guard let self else { return }; if self.scenes.map({ $0.window.frame }) != NSScreen.screens.map({ $0.frame }) { self.build() } }
    rebuild = w; DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: w)
  }
  @objc func leave() { away = true; apply() }
  @objc func comeBack() { away = false; apply() }
  @objc func powerChanged() { DispatchQueue.main.async { self.apply() } }
  var onBattery: Bool { IOPSGetProvidingPowerSourceType(IOPSCopyPowerSourcesInfo().takeRetainedValue()).takeUnretainedValue() as String == kIOPSBatteryPowerValue }
  @objc func apply() {
    let rest = away || store.bool(forKey: "paused") || (store.bool(forKey: "pauseOnBattery") && onBattery) || ProcessInfo.processInfo.isLowPowerModeEnabled
    for s in scenes { s.js("live.hold(\(rest || !s.window.occlusionState.contains(.visible)))") }
  }
  func beat() {
    if store.bool(forKey: "pauseOnBattery"), onBattery != wasOnBattery { wasOnBattery = onBattery; apply() }
    var info = host_cpu_load_info(), count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) } }
    guard ok == KERN_SUCCESS else { return }
    let t = info.cpu_ticks, idle = Double(t.2), all = Double(t.0) + Double(t.1) + idle + Double(t.3), d = all - ticks.1
    let load = d > 0 ? min(1, max(0, 1 - (idle - ticks.0) / d)) : 0.2; ticks = (idle, all)
    for s in scenes where s.window.occlusionState.contains(.visible) && !away { s.js("live.set({cpu:\(max(0.15, load)),pace:\(onBattery ? 0.5 : 1)})") }
  }
  func sendWeather() { let w = store.string(forKey: "weather") ?? ""; for s in scenes { s.js("live.weather('\(w)')") } }

  func menuNeedsUpdate(_ m: NSMenu) {
    m.removeAllItems()
    func add(_ to: NSMenu, _ t: String, _ a: Selector, _ on: Bool = false) -> NSMenuItem { let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off; to.addItem(i); return i }
    _ = add(m, say("Pause", "Duraklat"), #selector(pause), store.bool(forKey: "paused"))
    _ = add(m, say("Pause on battery", "Pilde duraklat"), #selector(pauseOnBattery), store.bool(forKey: "pauseOnBattery"))
    let sub = NSMenu(), now = store.string(forKey: "weather") ?? ""
    for (t, k) in skies { add(sub, t, #selector(weather(_:)), k == now).representedObject = k }
    let w = NSMenuItem(title: say("Weather", "Hava"), action: nil, keyEquivalent: ""); w.submenu = sub; m.addItem(w)
    _ = add(m, say("Open at login", "Girişte aç"), #selector(login), SMAppService.mainApp.status == .enabled)
    m.addItem(.separator()); _ = add(m, say("Quit", "Çık"), #selector(quit))
  }
  @objc func pause() { store.set(!store.bool(forKey: "paused"), forKey: "paused"); apply() }
  @objc func pauseOnBattery() { store.set(!store.bool(forKey: "pauseOnBattery"), forKey: "pauseOnBattery"); apply() }
  @objc func weather(_ i: NSMenuItem) { store.set(i.representedObject as? String ?? "", forKey: "weather"); sendWeather() }
  @objc func login() { let s = SMAppService.mainApp; do { if s.status == .enabled { try s.unregister() } else { try s.register() } } catch { NSLog("login item: %@", "\(error)") } }
  @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared, delegate = App()
app.delegate = delegate; app.setActivationPolicy(.accessory); app.run()
