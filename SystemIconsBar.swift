import AppKit
import SwiftUI
import ApplicationServices
import ServiceManagement

struct RunningApp: Identifiable {
    let app: NSRunningApplication
    let name: String
    let icon: NSImage
    var id: pid_t { app.processIdentifier }
    var favorite: FavoriteItem? {
        FavoriteItem.application(title: name, bundleIdentifier: app.bundleIdentifier,
                                 bundlePath: app.bundleURL?.path)
    }
}
struct StatusEntry: Identifiable {
    let id: String
    let pid: pid_t
    let title: String
    let appName: String
    let element: AXUIElement
    var favorite: FavoriteItem?
}

struct StatusCandidate {
    let pid: pid_t
    let name: String
    let bundleIdentifier: String?
    let bundlePath: String?
}
enum StatusScanner {
    // Optional AX attribute; not a universal API for other apps' status items.
    static func scan(_ apps: [StatusCandidate]) -> [StatusEntry] {
        // Set the timeout on our process globally; per-element timeouts are not inherited.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.15)
        let deadline = Date().addingTimeInterval(3)
        var entries: [StatusEntry] = []
        for candidate in apps {
            let pid = candidate.pid
            let name = candidate.name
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
                let title = description ?? "\(name) · \(index + 1)"
                let favorite = FavoriteItem.status(
                    title: title, appName: name, bundleIdentifier: candidate.bundleIdentifier,
                    bundlePath: candidate.bundlePath,
                    axIdentifier: attribute(child, "AXIdentifier") as? String, stableTitle: description)
                entries.append(StatusEntry(id: "\(pid):\(index)", pid: pid,
                                           title: title, appName: name, element: child, favorite: favorite))
            }
        }
        // The same persistent identity must correspond to exactly one status menu.
        let unique = FavoriteStore.uniqueKeys(entries.compactMap(\.favorite))
        return entries.map { entry in
            var result = entry
            if let key = entry.favorite?.key, !unique.contains(key) { result.favorite = nil }
            return result
        }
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
    @Published var placementError: String?
    @Published var collapsed = false
    @Published var loginEnabled = false
    @Published var message: String?
    @Published var search = ""
    @Published private(set) var favorites = FavoriteStore.load()
    var nativeSupported: Bool { ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27 }
    var activate: (RunningApp) -> Void = { _ in }
    var openFavorite: (FavoriteItem) -> Void = { _ in }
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
    var filteredFavorites: [FavoriteItem] {
        search.isEmpty ? favorites : favorites.filter {
            $0.title.localizedCaseInsensitiveContains(search) || $0.appName.localizedCaseInsensitiveContains(search)
        }
    }

    func isPinned(_ item: FavoriteItem) -> Bool { favorites.contains { $0.key == item.key } }

    func toggleFavorite(_ item: FavoriteItem) {
        setFavorites(FavoriteStore.toggling(item, in: favorites))
    }

    func moveFavorite(_ source: FavoriteKey, to target: FavoriteKey) {
        guard search.isEmpty else { return }
        setFavorites(FavoriteStore.moving(source, to: target, in: favorites))
    }

    func canMoveFavorite(_ key: FavoriteKey, by offset: Int) -> Bool {
        guard search.isEmpty, let index = favorites.firstIndex(where: { $0.key == key }) else { return false }
        return favorites.indices.contains(index + offset)
    }

    func moveFavorite(_ key: FavoriteKey, by offset: Int) {
        guard canMoveFavorite(key, by: offset), let index = favorites.firstIndex(where: { $0.key == key }) else { return }
        moveFavorite(key, to: favorites[index + offset].key)
    }

    func refreshFavoriteMetadata() {
        let available = apps.compactMap(\.favorite) + (hasAccess ? statusEntries.compactMap(\.favorite) : [])
        setFavorites(FavoriteStore.refreshingMetadata(favorites, from: available))
    }

    func favoriteRunningApp(_ item: FavoriteItem) -> RunningApp? {
        let matches = apps.filter { $0.favorite?.key == item.key && !$0.app.isTerminated }
        if let path = item.bundlePath, let exact = matches.first(where: { $0.app.bundleURL?.path == path }) { return exact }
        return matches.first
    }

    func favoriteStatus(_ item: FavoriteItem) -> StatusEntry? {
        guard hasAccess else { return nil }
        return statusEntries.first {
            $0.favorite?.key == item.key && NSRunningApplication(processIdentifier: $0.pid)?.isTerminated == false
        }
    }

    // Only open a real app matching the pinned identity; never a guessed file path.
    func favoriteApplicationURL(_ item: FavoriteItem) -> URL? {
        if let identifier = item.bundleIdentifier,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier),
           url.pathExtension.lowercased() == "app", FileManager.default.fileExists(atPath: url.path),
           Bundle(url: url)?.bundleIdentifier == identifier {
            return url
        }
        guard let path = item.bundlePath else { return nil }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        guard url.pathExtension.lowercased() == "app", let bundle = Bundle(url: url),
              FileManager.default.fileExists(atPath: path) else { return nil }
        if let identifier = item.bundleIdentifier, bundle.bundleIdentifier != identifier { return nil }
        return url
    }

    func favoriteAvailable(_ item: FavoriteItem) -> Bool {
        switch item.key.kind {
        case .application: return favoriteRunningApp(item) != nil || favoriteApplicationURL(item) != nil
        case .statusMenu: return favoriteStatus(item) != nil
        }
    }

    private func setFavorites(_ items: [FavoriteItem]) {
        guard items != favorites else { return }
        favorites = items
        FavoriteStore.save(items)
    }

}


private final class TrayLayout: ObservableObject {
    @Published var size: CGSize
    init(size: CGSize) { self.size = size }
}

private struct FavoriteDragPreview: Equatable {
    let source: FavoriteKey
    let target: FavoriteKey?
}

private struct TrayView: View {
    @ObservedObject var model: TrayModel
    @ObservedObject var layout: TrayLayout
    var recoveryWindow = false
    @FocusState private var searchFocused: Bool
    private enum Section: Hashable { case apps, status }
    @State private var section: Section = .apps
    @State private var showNativeInstructions = false
    let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
    private static let favoriteScrollSpace = "favorite-scroll"
    @State private var favoriteFrames: [FavoriteKey: CGRect] = [:]
    @State private var favoriteViewport: CGRect = .zero
    @GestureState private var favoriteDrag: FavoriteDragPreview? = nil

    init(model: TrayModel, layout: TrayLayout, recoveryWindow: Bool = false) {
        self.model = model
        self.layout = layout
        self.recoveryWindow = recoveryWindow
    }

    private var compact: Bool { layout.size.height < PanelGeometry.compactHeight }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            VStack(alignment: .leading, spacing: compact ? 8 : 12) {
                HStack {
                    Label("System Icons Bar", systemImage: "square.grid.2x2").font(.headline).lineLimit(1)
                    Spacer(minLength: 4)
                    Button(action: model.refresh) {
                        Image(systemName: "arrow.clockwise").frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help("Refresh running apps and status menus")
                    .accessibilityLabel("Refresh")
                }
                TextField("Search apps and status menus", text: $model.search)
                    .textFieldStyle(.roundedBorder).focused($searchFocused)
                Picker("List", selection: $section) {
                    Text("Apps (\(model.filteredApps.count))").tag(Section.apps)
                    Text(model.hasAccess && !model.scanning ? "Status menus (\(model.filteredStatus.count))" : "Status menus")
                        .tag(Section.status)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel("Choose list")
            }
            .layoutPriority(1)
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 12) {
                        Color.clear.frame(height: 0).id("top")
                        if let message = model.message {
                            Text(message).font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !model.favorites.isEmpty {
                            pinnedSection
                            Divider()
                        }
                        if recoveryWindow {
                            DisclosureGroup("Menu bar icon missing?") {
                                Text("Free menu bar space, then hold Command and drag the icon to a visible position. Reopen System Icons Bar from Applications or Spotlight at any time.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }.font(.caption)
                        }
                        if model.nativeEnabled {
                            nativeSetup
                            Divider()
                        }
                        if section == .apps { applicationsSection } else { statusSection }
                        // One scroll only: on very short displays the footer joins it,
                        // leaving the header/search/list switch accessible at all times.
                        if compact { footer }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 16)
                    .padding(.vertical, 2)
                }
                .background {
                    GeometryReader { geometry in
                        Color.clear.preference(key: FavoriteViewportPreference.self,
                                               value: geometry.frame(in: .named(Self.favoriteScrollSpace)))
                    }
                }
                .coordinateSpace(name: Self.favoriteScrollSpace)
                .onPreferenceChange(FavoriteFramesPreference.self) { favoriteFrames = $0 }
                .onPreferenceChange(FavoriteViewportPreference.self) { favoriteViewport = $0 }
                .onChange(of: section) { _ in proxy.scrollTo("top", anchor: .top) }
                .onChange(of: model.search) { _ in proxy.scrollTo("top", anchor: .top) }
                .onChange(of: model.message) { message in
                    if message != nil { proxy.scrollTo("top", anchor: .top) }
                }
            }
            .frame(minHeight: 0, maxHeight: .infinity)
            if !compact { footer.layoutPriority(1) }
        }
        .padding(compact ? 8 : 14)
        // Both AppKit surfaces propose exactly this measured content size;
        // changes to pins or error messages cannot grow the enclosing window.
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .onAppear { searchFocused = true }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            if model.nativeSupported {
                Toggle("Advanced: hide native menu bar icons (experimental)", isOn: Binding(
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
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize()
                Button("Quit", action: model.quit).controlSize(.small)
            }
        }
    }

    private func sectionHeading(_ title: String, count: Int?) -> some View {
        HStack {
            Text(title).font(.caption.weight(.semibold))
            Spacer()
            if let count { Text("\(count)").font(.caption2).monospacedDigit() }
        }.foregroundStyle(.secondary)
    }

    private var nativeSetup: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NATIVE HIDING SETUP").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            DisclosureGroup("Placement instructions", isExpanded: $showNativeInstructions) {
                Text("1. Hold Command and drag the System Icons Bar icon into a visible position.\n2. Hold Command and move the | separator to its left.\n3. Move status icons you want hidden to the left of |.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("hidden icons  |  [utility icon]  visible icons")
                    .font(.caption2.monospaced()).foregroundStyle(.secondary)
            }.font(.caption)
            Button(action: model.toggleCollapsed) {
                Label(model.collapsed ? "Show hidden menu bar icons" : "Hide menu bar icons",
                      systemImage: model.collapsed ? "chevron.left" : "chevron.right")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.bordered)
            if let error = model.placementError {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeading("STATUS MENUS", count: model.hasAccess && !model.scanning ? model.filteredStatus.count : nil)
            Text("Open supported original status menus or pin them for quick access.")
                .font(.caption).foregroundStyle(.secondary)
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
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(model.filteredStatus) { entry in
                        statusRow(entry)
                    }
                }
            }
        }
    }

    private func statusRow(_ entry: StatusEntry) -> some View {
        HStack(spacing: 4) {
            Button { model.pressStatus(entry) } label: {
                HStack {
                    if let icon = NSRunningApplication(processIdentifier: entry.pid)?.icon {
                        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                    } else {
                        Image(systemName: "menubar.rectangle").frame(width: 20, height: 20)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.title).lineLimit(1)
                        if entry.title != entry.appName {
                            Text(entry.appName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.caption)
                }.frame(minHeight: 30).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Open the app's original status menu")
            pinButton(entry.favorite)
        }
    }

    private var applicationsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeading("RUNNING APPLICATIONS", count: model.filteredApps.count)
            Text("Use the pin button to keep an app at the top.")
                .font(.caption).foregroundStyle(.secondary)
            if model.filteredApps.isEmpty {
                Text("No matching apps").font(.caption).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(model.filteredApps) { app in
                        appTile(app)
                    }
                }
            }
        }
    }

    // Pin and activation are sibling buttons, never nested buttons or simultaneous taps.
    private func pinButton(_ item: FavoriteItem?) -> some View {
        let pinned = item.map { model.isPinned($0) } ?? false
        let label = item.map { (pinned ? "Unpin " : "Pin ") + $0.title } ?? "This item cannot be pinned"
        return Button {
            if let item { model.toggleFavorite(item) }
        } label: {
            Image(systemName: item == nil ? "pin.slash" : (pinned ? "pin.fill" : "pin"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(pinned ? Color.accentColor : Color.primary)
                .frame(width: 26, height: 26)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(item == nil)
        .help(item == nil ? "No reliable persistent identifier for this item." : label)
        .accessibilityLabel(label)
    }

    private func appTile(_ app: RunningApp) -> some View {
        VStack(spacing: 2) {
            HStack {
                Spacer(minLength: 0)
                pinButton(app.favorite)
            }
            Button { model.activate(app) } label: {
                VStack(spacing: 4) {
                    Image(nsImage: app.icon).resizable().aspectRatio(contentMode: .fit)
                        .frame(width: 32, height: 32)
                    Text(app.name).font(.caption2).lineLimit(1)
                }
                .frame(maxWidth: .infinity, minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).help("Activate \(app.name)")
            .accessibilityLabel("Activate \(app.name)")
        }
    }

    private var pinnedSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeading("PINNED", count: model.filteredFavorites.count)
            if model.filteredFavorites.isEmpty {
                Text("No matching pinned items").font(.caption).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(model.filteredFavorites) { item in
                        favoriteTile(item)
                    }
                }
            }
        }
    }

    private func favoriteIcon(_ item: FavoriteItem) -> NSImage? {
        switch item.key.kind {
        case .application:
            if let running = model.favoriteRunningApp(item) { return running.icon }
            if let url = model.favoriteApplicationURL(item) { return NSWorkspace.shared.icon(forFile: url.path) }
        case .statusMenu:
            if let entry = model.favoriteStatus(item),
               let icon = NSRunningApplication(processIdentifier: entry.pid)?.icon { return icon }
            // The AX menu may disappear during updates or permission changes.
            // Its owner's icon can still be resolved without granting activation.
            if let identifier = item.bundleIdentifier {
                let owners = NSRunningApplication.runningApplications(withBundleIdentifier: identifier).filter { !$0.isTerminated }
                if let path = item.bundlePath, let icon = owners.first(where: { $0.bundleURL?.path == path })?.icon { return icon }
                if owners.count == 1, let icon = owners.first?.icon { return icon }
            }
            if let url = model.favoriteApplicationURL(item) { return NSWorkspace.shared.icon(forFile: url.path) }
        }
        return nil
    }

    private func favoriteTile(_ item: FavoriteItem) -> some View {
        let available = model.favoriteAvailable(item)
        let isStatus = item.key.kind == .statusMenu
        return VStack(spacing: 2) {
            HStack {
                if model.search.isEmpty && model.favorites.count > 1 {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                        .frame(width: 24, height: 26).contentShape(Rectangle())
                        .help("Drag onto another pin to reorder, or use Move earlier/later in the context menu")
                        .accessibilityLabel("Drag to reorder \(item.title)")
                        .highPriorityGesture(favoriteReorderGesture(item.key))
                }
                Spacer(minLength: 0)
                pinButton(item)
            }
            Button { model.openFavorite(item) } label: {
                VStack(spacing: 3) {
                    if let icon = favoriteIcon(item) {
                        Image(nsImage: icon).resizable().aspectRatio(contentMode: .fit)
                            .frame(width: 30, height: 30)
                    } else {
                        Image(systemName: isStatus ? "menubar.rectangle" : "app")
                            .font(.system(size: 25)).frame(width: 30, height: 30)
                    }
                    Text(item.title).font(.caption2).lineLimit(1)
                    Text(isStatus ? "Menu" : "App").font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 62)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!available)
            .opacity(available ? 1 : 0.48)
            .help(available ? (isStatus ? "Open status menu: " : "Open application: ") + item.title : "Temporarily unavailable: " + item.title)
            .accessibilityLabel((isStatus ? "Open status menu " : "Open application ") + item.title)
        }
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(favoriteDrag?.target == item.key ? Color.accentColor.opacity(0.13) : Color.clear)
                .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(favoriteDrag?.target == item.key ? Color.accentColor : Color.clear, lineWidth: 2)
                .allowsHitTesting(false)
        }
        .opacity(favoriteDrag?.source == item.key ? 0.6 : 1)
        .background {
            GeometryReader { geometry in
                Color.clear.preference(key: FavoriteFramesPreference.self,
                                       value: [item.key: geometry.frame(in: .named(Self.favoriteScrollSpace))])
            }
            .allowsHitTesting(false)
        }
        .contextMenu {
            Button("Move earlier") { model.moveFavorite(item.key, by: -1) }
                .disabled(!model.canMoveFavorite(item.key, by: -1))
            Button("Move later") { model.moveFavorite(item.key, by: 1) }
                .disabled(!model.canMoveFavorite(item.key, by: 1))
        }
    }

    private func favoriteReorderGesture(_ key: FavoriteKey) -> some Gesture {
        // Reordering is local to this grid, not a data transfer between apps.
        // Using a native pasteboard drag here can fail in transient popovers;
        // do a hit-tested local gesture instead, on the grip only.
        DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.favoriteScrollSpace))
            .updating($favoriteDrag) { value, preview, _ in
                let next = FavoriteDragPreview(source: key, target: favoriteTarget(source: key, at: value.location))
                if preview != next { preview = next }
            }
            .onEnded { value in
                // Recheck live frames, visibility, identities and current search.
                // A canceled gesture never calls this and GestureState clears its highlight.
                guard let target = favoriteTarget(source: key, at: value.location) else { return }
                model.moveFavorite(key, to: target)
            }
    }

    private func favoriteTarget(source: FavoriteKey, at location: CGPoint) -> FavoriteKey? {
        FavoriteStore.reorderTarget(source: source, location: location, frames: favoriteFrames,
                                    viewport: favoriteViewport, search: model.search, in: model.favorites)
    }

}


@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private let model = TrayModel()
    private let popover = NSPopover()
    private let popoverLayout = TrayLayout(size: CGSize(width: PanelGeometry.preferredWidth, height: PanelGeometry.popoverHeight))
    private let recoveryLayout = TrayLayout(size: CGSize(width: PanelGeometry.preferredWidth, height: PanelGeometry.recoveryHeight))
    private var positioningRecovery = false
    private var trigger: NSStatusItem!
    private var separator: NSStatusItem?
    private var recoveryWindow: NSWindow?
    private var screenObserver: NSObjectProtocol?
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
        model.openFavorite = { [weak self] in self?.openFavorite($0) }
        model.pressStatus = { [weak self] in self?.press($0) }
        model.toggleNative = { [weak self] in self?.toggleNative() }
        model.toggleCollapsed = { [weak self] in self?.toggleCollapsed() }
        model.refresh = { [weak self] in self?.refresh() }
        model.requestAccess = { [weak self] in self?.requestAccess() }
        model.toggleLogin = { [weak self] in self?.toggleLogin() }
        model.quit = { NSApp.terminate(nil) }
        popover.behavior = .transient
        popover.delegate = self
        let hosting = NSHostingController(rootView: TrayView(model: model, layout: popoverLayout))
        hosting.sizingOptions = []
        popover.contentViewController = hosting
        if model.nativeSupported && UserDefaults.standard.bool(forKey: "nativeEnabled") { enableNative() }
        // Never start collapsed.
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            let token = NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.popover.isShown || self.recoveryWindow?.isVisible == true else { return }
                self.refreshApps()
            }
            observers.append(token)
        }
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            // Display/Space geometry can change while collapsed; start expanded again.
            if self.model.collapsed { self.expand() }
            self.repositionSurfaces()
        }
        // Offer the independent window on first use of this release. A hidden
        // status item cannot reliably be detected using isVisible alone.
        let firstRun = !UserDefaults.standard.bool(forKey: "didShowRecoveryWindowV011")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, !self.popover.isShown, self.recoveryWindow?.isVisible != true else { return }
            if firstRun || !self.triggerAvailable() {
                self.showRecoveryWindow(reset: true)
            }
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        expand()
        trigger.isVisible = true
        showRecoveryWindow(reset: true)
        return false // Reopen is fully handled; AppKit need not create a default window.
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) {
        expand()
        if let separator { NSStatusBar.system.removeStatusItem(separator) }
        for token in observers { NSWorkspace.shared.notificationCenter.removeObserver(token) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
    }

    // The public visibility flag can be true when the menu bar is too crowded.
    // Geometry is a conservative safety check, not proof that another app's menu
    // isn't covering this item. Explicit reopen always uses the independent window.
    private func statusWindowFits(_ window: NSWindow?) -> Bool {
        guard let window, window.isVisible, let screen = window.screen else { return false }
        let frame = window.frame
        guard frame.width > 0, frame.height > 0, screen.frame.intersects(frame),
              frame.minX >= screen.frame.minX - 1, frame.maxX <= screen.frame.maxX + 1 else { return false }
        if screen.safeAreaInsets.top > 0 {
            let clearAreas = [screen.auxiliaryTopLeftArea, screen.auxiliaryTopRightArea].compactMap { $0 }
            return clearAreas.contains { frame.minX >= $0.minX - 1 && frame.maxX <= $0.maxX + 1 }
        }
        return true
    }
    private func triggerAvailable() -> Bool {
        trigger.isVisible && statusWindowFits(trigger.button?.window)
    }
    private func mouseScreen() -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    private func fitRecoveryWindow(_ window: NSWindow, to screen: NSScreen, center: Bool) {
        guard !positioningRecovery else { return }
        positioningRecovery = true
        defer { positioningRecovery = false }
        // Measure the real title bar and borders; visibleFrame excludes the notch and Dock.
        let sample = NSRect(x: 0, y: 0, width: PanelGeometry.preferredWidth, height: 400)
        let frame = window.frameRect(forContentRect: sample)
        let chrome = CGSize(width: frame.width - sample.width, height: frame.height - sample.height)
        let visible = screen.visibleFrame
        guard let size = PanelGeometry.recoveryContentSize(visible: visible, chrome: chrome) else { return }
        if recoveryLayout.size != size { recoveryLayout.size = size }
        let frameSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: size)).size
        let fitted = PanelGeometry.recoveryFrame(size: frameSize, visible: visible,
                                                  proposedOrigin: center ? nil : window.frame.origin)
        if window.frame != fitted { window.setFrame(fitted, display: true) }
    }

    private func showRecoveryWindow(reset: Bool, preferredScreen: NSScreen? = nil) {
        popover.performClose(nil)
        if reset { model.search = ""; model.message = nil; refresh() }
        let existing = recoveryWindow
        let window = existing ?? NSWindow(contentRect: NSRect(origin: .zero, size: recoveryLayout.size),
                                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        if existing == nil {
            recoveryWindow = window
            window.title = "System Icons Bar"
            window.isReleasedWhenClosed = false
            window.delegate = self
            let host = NSHostingController(rootView: TrayView(model: model, layout: recoveryLayout, recoveryWindow: true))
            // Intrinsic/minimum sizing must not fight the screen-constrained window frame.
            host.sizingOptions = []
            window.contentViewController = host
            window.contentMinSize = .zero
        }
        let wasVisible = window.isVisible
        if let screen = preferredScreen ?? (wasVisible ? window.screen : nil) ?? mouseScreen() {
            fitRecoveryWindow(window, to: screen, center: !wasVisible || preferredScreen != nil)
        } else { window.center() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        UserDefaults.standard.set(true, forKey: "didShowRecoveryWindowV011")
    }

    func windowDidChangeScreen(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === recoveryWindow,
              window.isVisible, !positioningRecovery else { return }
        if let screen = window.screen ?? mouseScreen() { fitRecoveryWindow(window, to: screen, center: false) }
    }

    private func repositionSurfaces() {
        if let window = recoveryWindow, window.isVisible, let screen = window.screen ?? mouseScreen() {
            fitRecoveryWindow(window, to: screen, center: false)
        }
        if popover.isShown {
            popover.performClose(nil)
            if triggerAvailable(), let button = trigger.button {
                showPopover(on: button)
            } else { showRecoveryWindow(reset: false) }
        }
    }

    private func showPopover(on button: NSStatusBarButton) {
        guard let anchorWindow = button.window, let screen = anchorWindow.screen else {
            showRecoveryWindow(reset: false); return
        }
        let anchor = anchorWindow.convertToScreen(button.convert(button.bounds, to: nil))
        guard let size = PanelGeometry.popoverContentSize(visible: screen.visibleFrame, anchor: anchor) else {
            showRecoveryWindow(reset: false, preferredScreen: screen); return
        }
        if popoverLayout.size != size { popoverLayout.size = size }
        popover.contentSize = size
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    // AppKit owns popover placement. If it flips or shifts the actual content
    // outside the anchor display, use the independent window as a fallback.
    func popoverDidShow(_ notification: Notification) {
        guard popover.isShown else { return }
        let screen = trigger.button?.window?.screen
        guard let screen, let view = popover.contentViewController?.view, let window = view.window else {
            showRecoveryWindow(reset: false, preferredScreen: screen); return
        }
        let content = window.convertToScreen(view.convert(view.bounds, to: nil))
        guard PanelGeometry.containsContent(content, visible: screen.visibleFrame),
              content.width + 1 >= popoverLayout.size.width,
              content.height + 1 >= popoverLayout.size.height else {
            showRecoveryWindow(reset: false, preferredScreen: screen); return
        }
    }

    private func closeSurfaces() {
        popover.performClose(nil)
        recoveryWindow?.orderOut(nil)
    }
    private func showAfterError(preferWindow: Bool) {
        if !preferWindow, triggerAvailable(), let button = trigger.button {
            showPopover(on: button)
        } else { showRecoveryWindow(reset: false) }
    }
    @objc private func togglePopover() {
        if popover.isShown { popover.performClose(nil); return }
        guard triggerAvailable(), let button = trigger.button else { showRecoveryWindow(reset: true); return }
        recoveryWindow?.orderOut(nil)
        model.search = ""
        model.message = nil
        refresh()
        showPopover(on: button)
    }
    private func refreshApps() {
        let me = ProcessInfo.processInfo.processIdentifier
        model.apps = NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.processIdentifier != me, !app.isTerminated,
                  app.activationPolicy == .regular, let name = app.localizedName else { return nil }
            let icon = app.icon ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil) ?? NSImage(size: NSSize(width: 32, height: 32))
            return RunningApp(app: app, name: name, icon: icon)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        model.refreshFavoriteMetadata()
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
        let candidates = NSWorkspace.shared.runningApplications.compactMap { app -> StatusCandidate? in
            guard app.processIdentifier != me, !app.isTerminated, let name = app.localizedName,
                  app.activationPolicy != .prohibited || app.bundleIdentifier == "com.apple.controlcenter" else { return nil }
            return StatusCandidate(pid: app.processIdentifier, name: name,
                                   bundleIdentifier: app.bundleIdentifier, bundlePath: app.bundleURL?.path)
        }
        scanQueue.async { [weak self] in
            let result = StatusScanner.scan(candidates)
            DispatchQueue.main.async {
                guard let self else { return }
                self.scanInProgress = false
                guard self.generation == request else { return }
                self.model.statusEntries = result
                self.model.scanning = false
                self.model.refreshFavoriteMetadata()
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
        let preferWindow = recoveryWindow?.isVisible == true
        closeSurfaces()
        if !item.app.activate(options: []) {
            model.message = "macOS did not activate \(item.name)."
            showAfterError(preferWindow: preferWindow)
        }
    }
    private func openFavorite(_ item: FavoriteItem) {
        switch item.key.kind {
        case .statusMenu:
            guard let status = model.favoriteStatus(item) else {
                model.message = "This pinned status menu is temporarily unavailable."
                refresh()
                return
            }
            press(status)
        case .application:
            if let running = model.favoriteRunningApp(item) {
                activate(running)
                return
            }
            guard let url = model.favoriteApplicationURL(item) else {
                model.message = "The pinned application could not be found."
                return
            }
            let preferWindow = recoveryWindow?.isVisible == true
            closeSurfaces()
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { [weak self] _, error in
                guard let error else { return }
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.model.message = "Could not open \(item.title): \(error.localizedDescription)"
                    self.showAfterError(preferWindow: preferWindow)
                }
            }
        }
    }
    private func press(_ entry: StatusEntry) {
        guard AXIsProcessTrusted(), NSRunningApplication(processIdentifier: entry.pid) != nil else {
            model.message = "This status menu is no longer available. Refresh and try again."
            refresh(); return
        }
        let preferWindow = recoveryWindow?.isVisible == true
        expand()
        closeSurfaces()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self else { return }
            self.scanQueue.async {
                let error = AXUIElementPerformAction(entry.element, kAXPressAction as CFString)
                DispatchQueue.main.async {
                    // AXPress can open a modal menu and time out while it is actually open.
                    guard error != .success, error != .cannotComplete else { return }
                    self.model.message = "macOS could not open this status menu. Try its original icon in the menu bar."
                    self.showAfterError(preferWindow: preferWindow)
                }
            }
        }
    }


    private func toggleNative() {
        guard model.nativeSupported else { return }
        if model.nativeEnabled {
            expand()
            if let separator { NSStatusBar.system.removeStatusItem(separator) }
            separator = nil; model.nativeEnabled = false; model.placementError = nil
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
    private func nativePlacementIssue() -> String? {
        guard model.nativeEnabled, triggerAvailable(),
              let controlWindow = trigger.button?.window, let separatorWindow = separator?.button?.window,
              let controlScreen = controlWindow.screen, separatorWindow.screen == controlScreen,
              separator?.isVisible == true, statusWindowFits(separatorWindow) else {
            return "Both the utility icon and | must be visible on the same display. Free menu bar space, then try Hide again."
        }
        guard separatorWindow.frame.maxX <= controlWindow.frame.minX + 1 else {
            return "Hold Command and drag | to the left of the System Icons Bar icon, then try Hide again."
        }
        return nil
    }
    private func expand() {
        separator?.length = 14
        separator?.button?.title = "|"
        model.collapsed = false
        model.placementError = nil
    }
    private func toggleCollapsed() {
        if model.collapsed {
            // Like Hide, dismiss the anchored popover before changing menu bar geometry.
            // Keep the independent recovery window available.
            popover.performClose(nil)
            expand()
            return
        }
        // Validate live geometry on the actual Hide click, never a cached result.
        guard model.nativeSupported, model.nativeEnabled else { return }
        if let issue = nativePlacementIssue() {
            model.placementError = issue
            return
        }
        guard let separator, let controlScreen = trigger.button?.window?.screen else { return }
        model.placementError = nil
        popover.performClose(nil)
        separator.button?.title = ""
        separator.length = (NSScreen.screens.map { $0.frame.width }.max() ?? controlScreen.frame.width) + 32
        model.collapsed = true
        // Recover if our own toggle moved outside visible menu bar geometry.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, self.model.collapsed else { return }
            guard self.triggerAvailable() else {
                self.expand()
                self.model.message = "Native hiding was undone because the control icon may be inaccessible."
                self.showRecoveryWindow(reset: false)
                return
            }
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
