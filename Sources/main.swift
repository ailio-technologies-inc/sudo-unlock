// sudo-unlock menu bar app: shows whether sudo is unlocked and for how long, and unlocks or locks it.
// The bundled `sudo-unlock` script does the work; this app only reads its state and runs it.
import AppKit
import ServiceManagement

private let symbolConfig = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular, scale: .medium)
private let lockedSymbol = "lock.shield"
private let unlockedSymbol = "shield.slash"

private func symbol(_ name: String, _ description: String) -> NSImage {
    let image = NSImage(systemSymbolName: name, accessibilityDescription: description)!
        .withSymbolConfiguration(symbolConfig)!
    image.isTemplate = true
    return image
}

struct SudoState: Equatable {
    var unlocked = false
    var until = Date.distantPast

    static let dir: URL = {
        let base = ProcessInfo.processInfo.environment["XDG_CACHE_HOME"]
            .map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cache")
        return base.appendingPathComponent("sudo-unlock")
    }()

    static func read() -> SudoState {
        func number(_ file: String) -> Int? {
            (try? String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8))
                .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
        guard let pid = number("pid"), let end = number("until"), kill(pid_t(pid), 0) == 0 else { return SudoState() }
        let until = Date(timeIntervalSince1970: TimeInterval(end))
        return until > Date() ? SudoState(unlocked: true, until: until) : SudoState()
    }

    var remaining: String {
        let minutes = max(0, Int((until.timeIntervalSinceNow / 60).rounded(.up)))
        return minutes >= 60 ? String(format: "%d:%02d", minutes / 60, minutes % 60) : "\(minutes)m"
    }

    var remainingLong: String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        return formatter.string(from: max(0, until.timeIntervalSinceNow)) ?? ""
    }
}

/// The time beside the icon, drawn by hand. An NSTextField here re-dirtied itself every time the menu
/// bar snapshotted the item (its updateLayer marks it for display, which asks for another snapshot),
/// so the app redrew the item hundreds of times a second and kept a CPU core busy.
final class TimeLabel: NSView {
    var stringValue = "" { didSet { if stringValue != oldValue { needsDisplay = true } } }
    var font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private var attributes: [NSAttributedString.Key: Any] { [.font: font, .foregroundColor: NSColor.labelColor] }
    var textSize: NSSize { (stringValue as NSString).size(withAttributes: attributes) }
    override var intrinsicContentSize: NSSize { textSize }
    override func draw(_ dirtyRect: NSRect) {
        let size = textSize
        (stringValue as NSString).draw(at: NSPoint(x: 0, y: floor((bounds.height - size.height) / 2)), withAttributes: attributes)
    }
}

/// The status item's content: a symbol that morphs between states and a time label that fades in and out.
final class StatusView: NSView {
    let icon = NSImageView()
    let label = TimeLabel()
    private(set) var unlocked = false
    private let iconWidth: CGFloat = 20
    private let gap: CGFloat = 1
    private let pad: CGFloat = 4

    override init(frame: NSRect) {
        super.init(frame: frame)
        icon.imageScaling = .scaleNone
        icon.image = symbol(lockedSymbol, "sudo locked")
        label.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        label.alphaValue = 0
        addSubview(icon)
        addSubview(label)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil } // clicks go to the status button

    private var textWidth: CGFloat { ceil(label.textSize.width) + 6 }

    var naturalWidth: CGFloat {
        unlocked ? pad + iconWidth + gap + textWidth + pad : pad + iconWidth + pad
    }

    // Whole-pixel frames, set only when they change. The menu bar redraws a snapshot of this view for
    // each display, and each snapshot runs layout(): a half-point frame that AppKit snaps to the
    // pixel grid "changed" on every pass, marked the item dirty, and asked for the next snapshot,
    // so the app redrew itself hundreds of times a second (a core's worth of CPU, all day).
    override func layout() {
        super.layout()
        let height = ceil(label.intrinsicContentSize.height)
        let iconFrame = NSRect(x: pad, y: 0, width: iconWidth, height: bounds.height).integral
        let labelFrame = NSRect(x: pad + iconWidth + gap, y: floor((bounds.height - height) / 2), width: textWidth, height: height).integral
        if icon.frame != iconFrame { icon.frame = iconFrame }
        if label.frame != labelFrame { label.frame = labelFrame }
    }

    func show(_ state: SudoState, animated: Bool) {
        let text = state.unlocked ? state.remaining : label.stringValue
        if label.stringValue != text { label.stringValue = text; needsLayout = true }
        guard state.unlocked != unlocked else { return }
        unlocked = state.unlocked
        let image = symbol(unlocked ? unlockedSymbol : lockedSymbol, unlocked ? "sudo unlocked" : "sudo locked")
        if animated {
            if #available(macOS 15, *) {
                icon.setSymbolImage(image, contentTransition: .replace.magic(fallback: .replace.downUp))
            } else {
                icon.setSymbolImage(image, contentTransition: .replace.downUp)
            }
            if unlocked, #available(macOS 15, *) { icon.addSymbolEffect(.bounce, options: .nonRepeating) }
        } else {
            icon.image = image
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = animated ? 0.25 : 0
            label.animator().alphaValue = unlocked ? 1 : 0
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: 30)
    private let view = StatusView()
    private var state = SudoState()
    private var timer: Timer?
    private var widthTimer: Timer?
    private var busy = false
    private var watcher: DispatchSourceFileSystemObject?

    private var cli: String { Bundle.main.path(forResource: "sudo-unlock", ofType: nil)! }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else { return }
        view.frame = button.bounds
        view.autoresizingMask = [.width, .height]
        button.addSubview(view)
        button.setAccessibilityLabel("sudo-unlock")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        refresh(animated: false)
        watch()
        if !UserDefaults.standard.bool(forKey: "didFirstLaunch") {
            UserDefaults.standard.set(true, forKey: "didFirstLaunch")
            try? SMAppService.mainApp.register() // open at login by default; the menu turns it off
        }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.refresh(animated: true) }
    }

    /// React the moment the CLI writes or removes its state files, whoever ran it.
    private func watch() {
        try? FileManager.default.createDirectory(at: SudoState.dir, withIntermediateDirectories: true)
        let fd = open(SudoState.dir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in self?.refresh(animated: true) }
        source.setCancelHandler { close(fd) }
        source.resume()
        watcher = source
    }

    private func refresh(animated: Bool) {
        let new = SudoState.read()
        let changed = new.unlocked != state.unlocked
        state = new
        view.show(new, animated: animated)
        setWidth(view.naturalWidth, animated: animated && changed)
    }

    /// Status items can't animate their length, so step it over a few frames.
    private func setWidth(_ target: CGFloat, animated: Bool) {
        widthTimer?.invalidate()
        let start = item.length
        guard animated, abs(target - start) > 1 else { item.length = target; return }
        let began = Date()
        widthTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] t in
            let p = min(1, Date().timeIntervalSince(began) / 0.22)
            let eased = 1 - pow(1 - p, 3)
            self?.item.length = start + (target - start) * eased
            if p >= 1 { t.invalidate() }
        }
    }

    // MARK: menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        state = SudoState.read()
        let header = NSMenuItem()
        header.view = StatusMenuHeader(unlocked: state.unlocked, subtitle: state.unlocked
            ? "Until \(state.until.formatted(date: .omitted, time: .shortened)) · \(state.remainingLong) left"
            : "Touch ID once, then stay unlocked")
        header.isEnabled = false
        menu.addItem(header)
        if state.unlocked {
            menu.addItem(action("Lock Now", "lock", key: "l", symbol: "lock.fill", detail: "Require Touch ID again", tint: .systemOrange))
        }
        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: state.unlocked ? "Extend" : "Unlock for"))
        menu.addItem(action("30 Minutes", "30m", symbol: "timer", detail: "For a quick task"))
        menu.addItem(action("1 Hour", "1h", symbol: "clock", detail: "For a focused session"))
        menu.addItem(action("4 Hours", "4h", symbol: "hourglass", detail: "For a longer job"))
        menu.addItem(action("Until End of Day", "today", symbol: "moon", detail: "Until 23:59 tonight"))
        menu.addItem(.separator())
        if !FileManager.default.fileExists(atPath: "/etc/sudoers.d/sudo-unlock") {
            let setup = NSMenuItem(title: "Finish Setup…", action: #selector(runSetup), keyEquivalent: "")
            setup.target = self
            setup.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
            style(setup, title: "Finish Setup…", detail: "Set up Touch ID and the unlock guard", symbol: "checklist", tint: .systemOrange)
            menu.addItem(setup)
        } else if !state.unlocked, let policy = zeroTimeoutPolicy() {
            // An unlock that holds proves the policy doesn't apply (an unreadable later rule may override it).
            let fix = NSMenuItem(title: "Unlocks Can't Hold Here: Fix…", action: #selector(runSetup), keyEquivalent: "")
            fix.target = self
            fix.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
            fix.toolTip = "\(policy) sets timestamp_timeout=0, so sudo asks for every command and an unlock locks again at once. Setup explains it and asks before adding a rule that lets one approval last 5 minutes."
            style(fix, title: "Fix Unlock Policy…", detail: "Adjust this Mac's sudo timeout", symbol: "wrench.and.screwdriver", tint: .systemOrange)
            menu.addItem(fix)
        }
        let admin = NSMenuItem(title: "Also Approve Admin Prompts", action: #selector(toggleAdmin), keyEquivalent: "")
        admin.target = self
        admin.state = adminPromptsOn ? .on : .off
        admin.toolTip = "While sudo is unlocked, macOS administrator dialogs (installers, \"Allow administrator access for …\", System Settings' lock) are approved too. Restored when sudo locks."
        admin.isEnabled = FileManager.default.fileExists(atPath: "/usr/local/libexec/sudo-unlock-admin") && !busy
        style(admin, title: "Also Approve Admin Prompts", detail: "Approve macOS admin dialogs too", symbol: "checkmark.shield", tint: .systemTeal, checked: adminPromptsOn)
        menu.addItem(admin)
        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        style(login, title: "Open at Login", detail: "Start sudo-unlock when you sign in", symbol: "sunrise", tint: .systemIndigo, checked: SMAppService.mainApp.status == .enabled)
        menu.addItem(login)
        let quit = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        style(quit, title: "Quit sudo-unlock", detail: nil, symbol: "power", tint: .secondaryLabelColor)
        menu.addItem(quit)
    }

    private func action(_ title: String, _ arg: String, key: String = "", symbol name: String, detail: String? = nil, tint: NSColor = .systemIndigo) -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: #selector(run(_:)), keyEquivalent: key)
        mi.target = self
        mi.representedObject = arg
        mi.isEnabled = !busy
        style(mi, title: title, detail: detail, symbol: name, tint: tint)
        return mi
    }

    private func style(_ item: NSMenuItem, title: String, detail: String?, symbol: String, tint: NSColor, checked: Bool? = nil) {
        item.view = MenuRowView(item: item, title: title, detail: detail, symbol: symbol, tint: tint, checked: checked)
    }

    func menu(_ menu: NSMenu, willHighlight highlightedItem: NSMenuItem?) {
        for item in menu.items {
            (item.view as? MenuRowView)?.highlighted = item === highlightedItem
        }
    }

    @objc private func run(_ sender: NSMenuItem) {
        let args = (sender.representedObject as? [String]) ?? (sender.representedObject as? String).map { [$0] }
        guard let args, !busy else { return }
        busy = true
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cli)
        process.arguments = args
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.busy = false; self?.refresh(animated: true) }
        }
        do { try process.run() } catch { busy = false }
    }

    /// The /etc/sudoers.d file whose timestamp_timeout wins, while it is 0 (a managed Mac's policy, e.g. Jamf's
    /// sudo_timeout): sudo then keeps no approval, so an unlock can't hold. Same rule as the CLI's zero_timeout:
    /// files in byte order, names with a dot or ending in ~ skipped, the last setting wins.
    private func zeroTimeoutPolicy() -> String? {
        let dir = "/etc/sudoers.d"
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir),
              let re = try? NSRegularExpression(pattern: #"^\s*Defaults(?:[:!>@]\S*)?\s.*timestamp_timeout\s*=\s*(-?[0-9.]+)"#, options: .anchorsMatchLines)
        else { return nil }
        var last: (file: String, value: Double)?
        for name in names.sorted(by: { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) })
        where !name.contains(".") && !name.hasSuffix("~") {
            let path = "\(dir)/\(name)"
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            if let m = re.matches(in: text, range: range).last, let r = Range(m.range(at: 1), in: text), let v = Double(text[r]) {
                last = (path, v)
            }
        }
        guard let last, last.value == 0 else { return nil }
        return last.file
    }

    private var adminPromptsOn: Bool {
        let base = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config")
        let text = (try? String(contentsOf: base.appendingPathComponent("sudo-unlock/config"), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").contains("admin_prompts=on")
    }

    @objc private func toggleAdmin() {
        let item = NSMenuItem()
        item.representedObject = ["admin-prompts", adminPromptsOn ? "off" : "on"]
        run(item)
    }

    @objc private func runSetup() {
        // A .command file opens in Terminal without Apple Events, so the signed app needs no automation entitlement.
        let quoted = cli.replacingOccurrences(of: "'", with: "'\\''")
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("sudo-unlock-setup.command")
        let script = "#!/bin/zsh\n'\(quoted)' setup\nrm -f \"$0\"\n"
        guard (try? script.write(to: file, atomically: true, encoding: .utf8)) != nil else { NSSound.beep(); return }
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        NSWorkspace.shared.open(file)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSSound.beep()
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
