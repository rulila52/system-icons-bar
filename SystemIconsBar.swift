import AppKit
import SwiftUI
import ApplicationServices
import ServiceManagement

struct RunningApp: Identifiable {
    let app: NSRunningApplication
    let name: String
    let icon: NSImage
    var id: pid_t { app.processIdentifier }
}
struct StatusEntry: Identifiable {
    let id: String
    let pid: pid_t
    let title: String
    let appName: String
    let element: AXUIElement
}
enum StatusScanner {
    // Optional AX attribute; not a universal API for other apps' status items.
    static func scan(_ apps: [(pid_t, String)]) -> [StatusEntry] {
        // Set the timeout on our process globally; per-element timeouts are not inherited.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.15)
        let deadline = Date().addingTimeInterval(3)
        var entries: [StatusEntry] = []
        for (pid, name) in apps {
            guard Date() < deadline else { break }
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.15)
            guard let bar = attribute(app, "AXExtrasMenuBar"),
                  CFGetTypeID(bar) == AXUIElementGetTypeID() else { continue }
            let element = bar as! AXUIElement
            guard let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement] else { continue }
            for (index, child) in children.prefix(20).enumerated() {
                guard Date() < deadline else { break }
                var actions: CFArray?
                guard AXUIElementCopyActionNames(child, &actions) == .success,
                      let names = actions as? [String], names.contains(kAXPressAction) else { continue }
                let description = [kAXTitleAttribute, kAXDescriptionAttribute].compactMap {
                    attribute(child, $0) as? String
                }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
                entries.append(StatusEntry(id: "\(pid):\(index)", pid: pid,
                                           title: description ?? "\(name) · \(index + 1)",
                                           appName: name, element: child))
            }
        }
        return entries
    }
    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &result) == .success else { return nil }
        return result
    }
}

final class TrayModel: ObservableObject {
    @Published var apps: [RunningApp] = []
    @Published var statusEntries: [StatusEntry] = []
    @Published var hasAccess = false
    @Published var scanning = false
    @Published var nativeEnabled = false
    @Published var collapsed = false
    @Published var loginEnabled = false
    @Published var message: String?
    @Published var search = ""
    var nativeSupported: Bool { ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27 }
    var activate: (RunningApp) -> Void = { _ in }
    var pressStatus: (StatusEntry) -> Void = { _ in }
    var toggleNative: () -> Void = {}
    var toggleCollapsed: () -> Void = {}
    var requestAccess: () -> Void = {}
    var refresh: () -> Void = {}
    var toggleLogin: () -> Void = {}
    var quit: () -> Void = {}
    var filteredApps: [RunningApp] {
        search.isEmpty ? apps : apps.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }
    var filteredStatus: [StatusEntry] {
        search.isEmpty ? statusEntries : statusEntries.filter {
            $0.title.localizedCaseInsensitiveContains(search) || $0.appName.localizedCaseInsensitiveContains(search)
        }
    }
}


struct TrayView: View {
    @ObservedObject var model: TrayModel
    let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("System Icons Bar", systemImage: "square.grid.2x2").font(.headline)
                Spacer()
                Button(action: model.refresh) { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Refresh running apps and status menus")
                    .accessibilityLabel("Refresh")
            }
            TextField("Search apps and status menus", text: $model.search).textFieldStyle(.roundedBorder)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if model.nativeEnabled {
                        Button(action: model.toggleCollapsed) {
                            Label(model.collapsed ? "Show hidden menu bar icons" : "Hide menu bar icons",
                                  systemImage: model.collapsed ? "chevron.left" : "chevron.right")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.bordered)
                        Text("Hold ⌘ and drag icons to the left of the | separator to hide them.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Text("STATUS MENUS").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    if !model.hasAccess {
                        Text("Allow Accessibility to open status menus that apps expose. Optional; no screen recording.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Enable Accessibility", action: model.requestAccess)
                    } else if model.scanning {
                        HStack { ProgressView().controlSize(.small); Text("Looking for status menus…").font(.caption) }
                    } else if model.filteredStatus.isEmpty {
                        Text("No accessible status menus found. Some apps and macOS versions do not expose them.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(model.filteredStatus) { entry in
                            Button { model.pressStatus(entry) } label: {
                                HStack {
                                    if let icon = model.apps.first(where: { $0.id == entry.pid })?.icon {
                                        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                                    } else {
                                        Image(systemName: "menubar.rectangle").frame(width: 20)
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(entry.title).lineLimit(1)
                                        if entry.title != entry.appName {
                                            Text(entry.appName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.up.right").font(.caption)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).help("Open the app's original status menu")
                        }
                    }
                    Divider()
                    Text("RUNNING APPLICATIONS").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    if model.filteredApps.isEmpty {
                        Text("No matching apps").font(.caption).foregroundStyle(.secondary)
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(model.filteredApps) { app in
                                Button { model.activate(app) } label: {
                                    VStack(spacing: 4) {
                                        Image(nsImage: app.icon).resizable().aspectRatio(contentMode: .fit)
                                            .frame(width: 34, height: 34)
                                        Text(app.name).font(.caption2).lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 60)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).help("Activate \(app.name)")
                                .accessibilityLabel("Activate \(app.name)")
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(maxHeight: 350)
            if let message = model.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            if model.nativeSupported {
                Toggle("Native menu bar hiding (experimental)", isOn: Binding(
                    get: { model.nativeEnabled }, set: { _ in model.toggleNative() }))
                    .controlSize(.small)
            } else {
                Text("Native hiding is unavailable on macOS 27 and newer.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Toggle("Open at login", isOn: Binding(get: { model.loginEnabled }, set: { _ in model.toggleLogin() }))
                    .controlSize(.small)
                Spacer()
                Button("Quit", action: model.quit).controlSize(.small)
            }
        }.padding(14).frame(width: 340)
    }
}


@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = TrayModel()
    private let popover = NSPopover()
    private var trigger: NSStatusItem!
    private var separator: NSStatusItem?
    private var observers: [NSObjectProtocol] = []
    private var generation = 0
    private var scanInProgress = false
    private let scanQueue = DispatchQueue(label: "com.local.SystemIconsBar.statusScan", qos: .userInitiated)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        trigger = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        trigger.autosaveName = "SystemIconsBar.trigger"
        trigger.isVisible = true
        if let button = trigger.button {
            button.image = NSImage(systemSymbolName: "chevron.up.square", accessibilityDescription: "System Icons Bar")
            button.image?.isTemplate = true
            button.toolTip = "System Icons Bar"
            button.target = self
            button.action = #selector(togglePopover)
        }
        model.activate = { [weak self] in self?.activate($0) }
        model.pressStatus = { [weak self] in self?.press($0) }
        model.toggleNative = { [weak self] in self?.toggleNative() }
        model.toggleCollapsed = { [weak self] in self?.toggleCollapsed() }
        model.refresh = { [weak self] in self?.refresh() }
        model.requestAccess = { [weak self] in self?.requestAccess() }
        model.toggleLogin = { [weak self] in self?.toggleLogin() }
        model.quit = { NSApp.terminate(nil) }
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: TrayView(model: model))
        if model.nativeSupported && UserDefaults.standard.bool(forKey: "nativeEnabled") { enableNative() }
        // Never start collapsed.
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            let token = NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.popover.isShown else { return }
                self.refreshApps()
            }
            observers.append(token)
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        expand()
        trigger.isVisible = true
        if !popover.isShown { togglePopover() }
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        expand()
        if let separator { NSStatusBar.system.removeStatusItem(separator) }
        for token in observers { NSWorkspace.shared.notificationCenter.removeObserver(token) }
    }
    @objc private func togglePopover() {
        if popover.isShown { popover.performClose(nil); return }
        guard let button = trigger.button else { return }
        model.search = ""
        model.message = nil
        refresh()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
    private func refreshApps() {
        let me = ProcessInfo.processInfo.processIdentifier
        model.apps = NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.processIdentifier != me, !app.isTerminated,
                  app.activationPolicy == .regular, let name = app.localizedName else { return nil }
            let icon = app.icon ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil) ?? NSImage(size: NSSize(width: 32, height: 32))
            return RunningApp(app: app, name: name, icon: icon)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private func refresh() {
        refreshApps()
        model.loginEnabled = SMAppService.mainApp.status == .enabled
        model.hasAccess = AXIsProcessTrusted()
        guard model.hasAccess else { generation += 1; model.statusEntries = []; model.scanning = false; return }
        guard !scanInProgress else { return }
        scanInProgress = true
        model.scanning = true
        generation += 1
        let request = generation
        let me = ProcessInfo.processInfo.processIdentifier
        let candidates = NSWorkspace.shared.runningApplications.compactMap { app -> (pid_t, String)? in
            guard app.processIdentifier != me, !app.isTerminated, let name = app.localizedName,
                  app.activationPolicy != .prohibited || app.bundleIdentifier == "com.apple.controlcenter" else { return nil }
            return (app.processIdentifier, name)
        }
        scanQueue.async { [weak self] in
            let result = StatusScanner.scan(candidates)
            DispatchQueue.main.async {
                guard let self else { return }
                self.scanInProgress = false
                guard self.generation == request else { return }
                self.model.statusEntries = result
                self.model.scanning = false
            }
        }
    }
    private func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        model.message = "After granting permission in System Settings, click Refresh."
        refresh()
    }
    private func activate(_ item: RunningApp) {
        guard !item.app.isTerminated else { model.message = "This application has closed."; refresh(); return }
        popover.performClose(nil)
        if !item.app.activate(options: []) {
            model.message = "macOS did not activate \(item.name)."
            if let button = trigger.button { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) }
        }
    }
    private func press(_ entry: StatusEntry) {
        guard AXIsProcessTrusted(), NSRunningApplication(processIdentifier: entry.pid) != nil else {
            model.message = "This status menu is no longer available. Refresh and try again."
            refresh(); return
        }
        expand()
        popover.performClose(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self else { return }
            self.scanQueue.async {
                let error = AXUIElementPerformAction(entry.element, kAXPressAction as CFString)
                DispatchQueue.main.async {
                    // AXPress can open a modal menu and time out while it is actually open.
                    guard error != .success, error != .cannotComplete else { return }
                    self.model.message = "macOS could not open this status menu. Try its original icon in the menu bar."
                    if let button = self.trigger.button {
                        self.popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                    }
                }
            }
        }
    }


    private func toggleNative() {
        guard model.nativeSupported else { return }
        if model.nativeEnabled {
            expand()
            if let separator { NSStatusBar.system.removeStatusItem(separator) }
            separator = nil; model.nativeEnabled = false
        } else { enableNative() }
        UserDefaults.standard.set(model.nativeEnabled, forKey: "nativeEnabled")
    }
    private func enableNative() {
        guard separator == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: 14)
        item.autosaveName = "SystemIconsBar.separator"
        item.isVisible = true
        item.button?.title = "|"
        item.button?.toolTip = "Drag with Command to set the hidden zone"
        item.button?.setAccessibilityLabel("Hidden icons separator")
        separator = item; model.nativeEnabled = true
    }
    private func expand() {
        separator?.length = 14
        separator?.button?.title = "|"
        model.collapsed = false
    }
    private func toggleCollapsed() {
        if model.collapsed { expand(); return }
        guard model.nativeSupported, let separator,
              let controlWindow = trigger.button?.window, let separatorWindow = separator.button?.window,
              let controlScreen = controlWindow.screen,
              separatorWindow.screen == controlScreen,
              separatorWindow.frame.maxX <= controlWindow.frame.minX + 1 else {
            model.message = "Hold Command and move the | separator to the left of the System Icons Bar icon."
            return
        }
        popover.performClose(nil)
        separator.button?.title = ""
        separator.length = (NSScreen.screens.map { $0.frame.width }.max() ?? controlScreen.frame.width) + 32
        model.collapsed = true
        // Recover if our own toggle moved offscreen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, self.model.collapsed else { return }
            guard let window = self.trigger.button?.window, let screen = window.screen,
                  screen.frame.intersects(window.frame) else { self.expand(); return }
        }
    }
    private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
            if SMAppService.mainApp.status == .requiresApproval {
                model.message = "Approve System Icons Bar in System Settings → General → Login Items."
            }
        } catch { model.message = "Could not change launch at login: \(error.localizedDescription)" }
        model.loginEnabled = SMAppService.mainApp.status == .enabled
    }
}

@main
struct SystemIconsBar {
    @MainActor static func main() {
        if NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.local.SystemIconsBar")
            .contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated }) {
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
        withExtendedLifetime(delegate) {}
    }
}
