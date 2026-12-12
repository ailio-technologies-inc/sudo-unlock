// Draws the page's menu illustration, site/public/img/menu.png: the menu bar with sudo unlocked and the app's menu
// open beneath it, as the app draws them (SF Symbols lock.shield and shield.slash, the items of Sources/main.swift).
// Run from the repository root: swift site/render-images.swift
import AppKit

let scale: CGFloat = 2
let size = NSSize(width: 400, height: 300)

func render(_ size: NSSize, to path: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    // top-left origin, like the screen
    ctx.cgContext.translateBy(x: 0, y: size.height)
    ctx.cgContext.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("wrote \(path)")
}

func rgb(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}

/// An SF Symbol filled with one colour, drawn with its centre at `center`.
func symbol(_ name: String, _ points: CGFloat, _ color: NSColor, at center: NSPoint, weight: NSFont.Weight = .regular) {
    let config = NSImage.SymbolConfiguration(pointSize: points, weight: weight, scale: .medium)
    let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    let tinted = NSImage(size: base.size, flipped: false) { r in
        base.draw(in: r)
        color.set()
        r.fill(using: .sourceAtop)
        return true
    }
    tinted.draw(in: NSRect(x: center.x - base.size.width / 2, y: center.y - base.size.height / 2,
                           width: base.size.width, height: base.size.height),
                from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

func text(_ s: String, _ font: NSFont, _ color: NSColor, x: CGFloat, midY: CGFloat, alignRight: Bool = false) {
    let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
    let w = a.size().width
    a.draw(at: NSPoint(x: alignRight ? x - w : x, y: midY - a.size().height / 2))
}

render(size, to: "site/public/img/menu.png") {
    let bounds = NSRect(origin: .zero, size: size)
    // the desktop: the menu bar colour of the screenshots, fading darker
    NSGradient(colors: [rgb(0x5c7092), rgb(0x3d4c69)])!.draw(in: bounds, angle: 90)

    // the menu bar
    let bar = NSRect(x: 0, y: 0, width: size.width, height: 26)
    rgb(0xffffff, 0.10).setFill(); bar.fill()
    let white = NSColor.white
    let barFont = NSFont.systemFont(ofSize: 13.5, weight: .regular)
    // sudo-unlock's item, highlighted because its menu is open: shield.slash and the time left
    let item = NSRect(x: 104, y: 3, width: 62, height: 20)
    rgb(0xffffff, 0.22).setFill(); NSBezierPath(roundedRect: item, xRadius: 5, yRadius: 5).fill()
    symbol("shield.slash", 14, white, at: NSPoint(x: item.minX + 14, y: 13))
    let digits = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
    text("55m", digits, white, x: item.minX + 25, midY: 13)
    symbol("wifi", 13, white, at: NSPoint(x: 186, y: 13))
    symbol("magnifyingglass", 12.5, white, at: NSPoint(x: 210, y: 13))
    text("Sat 12 Dec  13:25", barFont, white, x: size.width - 12, midY: 13, alignRight: true)

    // the menu, under the item
    let rows: [(kind: String, title: String, icon: String?, extra: String?)] = [
        ("header", "sudo unlocked until 14:20", "shield.slash", nil),
        ("item", "Lock Now", "lock.fill", "⌘L"),
        ("sep", "", nil, nil),
        ("section", "Extend", nil, nil),
        ("item", "30 Minutes", "clock", nil),
        ("item", "1 Hour", "clock", nil),
        ("item", "4 Hours", "clock", nil),
        ("item", "Until End of Day", "moon", nil),
        ("sep", "", nil, nil),
        ("item", "Also Approve Admin Prompts", nil, nil),
        ("check", "Open at Login", nil, nil),
        ("item", "Quit", nil, "⌘Q"),
    ]
    let rowH: CGFloat = 22, sepH: CGFloat = 11, sectionH: CGFloat = 22
    let menuH = rows.reduce(CGFloat(10)) { $0 + ($1.kind == "sep" ? sepH : $1.kind == "section" ? sectionH : rowH) }
    let menu = NSRect(x: item.minX, y: 29, width: 250, height: menuH)
    let shape = NSBezierPath(roundedRect: menu, xRadius: 10, yRadius: 10)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
    shadow.shadowBlurRadius = 22
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    rgb(0xececec, 0.96).setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    rgb(0x000000, 0.14).setStroke(); shape.lineWidth = 0.5; shape.stroke()
    rgb(0xffffff, 0.6).setStroke()
    NSBezierPath(roundedRect: menu.insetBy(dx: 0.75, dy: 0.75), xRadius: 9.5, yRadius: 9.5).stroke()

    let ink = rgb(0x1d1d1f), grey = rgb(0x000000, 0.42), font = NSFont.menuFont(ofSize: 13)
    let checkX = menu.minX + 15, iconX = menu.minX + 32, titleX = menu.minX + 44
    var y = menu.minY + 5
    for row in rows {
        switch row.kind {
        case "sep":
            rgb(0x000000, 0.11).setFill()
            NSRect(x: menu.minX + 10, y: y + sepH / 2 - 0.5, width: menu.width - 20, height: 1).fill()
            y += sepH
        case "section":
            text(row.title, .systemFont(ofSize: 11, weight: .bold), grey, x: menu.minX + 14, midY: y + sectionH / 2 + 1)
            y += sectionH
        default:
            let mid = y + rowH / 2
            let color = row.kind == "header" ? grey : ink
            if row.kind == "check" { symbol("checkmark", 11, ink, at: NSPoint(x: checkX, y: mid), weight: .semibold) }
            if let icon = row.icon { symbol(icon, 13, color, at: NSPoint(x: iconX, y: mid)) }
            text(row.title, font, color, x: titleX, midY: mid) // AppKit lines every title up, icon or not
            if let key = row.extra { text(key, font, grey, x: menu.maxX - 14, midY: mid, alignRight: true) }
            y += rowH
        }
    }
}

// The two states, img/locked.png and img/unlocked.png: a piece of the menu bar, zoomed so the icon reads at the page's
// 300 by 64, with the item and its neighbours (Wi-Fi, Spotlight, the clock) whole and the item at the same place in both.
func barState(_ path: String, unlocked: Bool) {
    let size = NSSize(width: 300, height: 64)
    render(size, to: path) {
        NSGradient(colors: [rgb(0x5c7092), rgb(0x4d5f80)])!.draw(in: NSRect(origin: .zero, size: size), angle: 90)
        let zoom: CGFloat = 1.75
        let cg = NSGraphicsContext.current!.cgContext
        cg.saveGState()
        // the bar's 26 points, zoomed and centred vertically
        cg.translateBy(x: 0, y: (size.height - 26 * zoom) / 2)
        cg.scaleBy(x: zoom, y: zoom)
        let w = size.width / zoom
        let white = NSColor.white
        let barFont = NSFont.systemFont(ofSize: 13.5, weight: .regular)
        // right to left: the clock, Spotlight, Wi-Fi, then sudo-unlock's item, its icon at the same x in both states
        text("13:25", barFont, white, x: w - 8, midY: 13, alignRight: true)
        symbol("magnifyingglass", 12.5, white, at: NSPoint(x: w - 58, y: 13))
        symbol("wifi", 13, white, at: NSPoint(x: w - 80, y: 13))
        let iconX: CGFloat = 26
        if unlocked {
            symbol("shield.slash", 14, white, at: NSPoint(x: iconX, y: 13))
            text("45m", NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular), white, x: iconX + 11, midY: 13)
        } else {
            symbol("lock.shield", 14, white, at: NSPoint(x: iconX, y: 13))
        }
        cg.restoreGState()
    }
}
barState("site/public/img/locked.png", unlocked: false)
barState("site/public/img/unlocked.png", unlocked: true)
