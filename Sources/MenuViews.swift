import SwiftUI

struct StatusMenuContent: View {
    let unlocked: Bool
    let subtitle: String

    var body: some View {
        let tint = Color(nsColor: unlocked ? .systemTeal : .secondaryLabelColor)
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: unlocked ? "shield.slash" : "lock.shield")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(tint)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(unlocked ? "sudo unlocked" : "sudo locked")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 15)
        .frame(width: 300, height: 68)
        .accessibilityElement()
        .accessibilityLabel("\(unlocked ? "sudo unlocked" : "sudo locked"). \(subtitle)")
    }
}

final class StatusMenuHeader: NSHostingView<StatusMenuContent> {
    init(unlocked: Bool, subtitle: String) {
        super.init(rootView: StatusMenuContent(unlocked: unlocked, subtitle: subtitle))
        frame = NSRect(x: 0, y: 0, width: 300, height: 68)
    }

    required init(rootView: StatusMenuContent) { super.init(rootView: rootView) }
    required init?(coder: NSCoder) { fatalError() }
    override var intrinsicContentSize: NSSize { NSSize(width: 300, height: 68) }
}

struct MenuRowContent: View {
    let title: String
    let detail: String?
    let symbol: String
    let tint: NSColor
    let checked: Bool?
    let keyEquivalent: String
    let enabled: Bool
    let action: () -> Void
    var highlighted = false

    var body: some View {
        let tint = Color(nsColor: self.tint)
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tint.opacity(0.13))
                Image(systemName: symbol)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tint)
            }
            .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let detail {
                    Text(detail)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: 8)
            if let checked {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(checked ? Color(nsColor: .systemTeal) : Color(nsColor: .tertiaryLabelColor))
            } else if !keyEquivalent.isEmpty {
                Text("⌘\(keyEquivalent.uppercased())")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .frame(width: 300, height: detail == nil ? 36 : 43)
        .background {
            if highlighted {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.09))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
            }
        }
        .contentShape(Rectangle())
        .opacity(enabled ? 1 : 0.45)
        .onTapGesture(perform: action)
        .accessibilityElement()
        .accessibilityLabel(detail.map { "\(title). \($0)" } ?? title)
        .accessibilityAddTraits(.isButton)
    }
}

/// A SwiftUI row inside a real NSMenuItem: the menu still owns tracking, actions and key equivalents.
final class MenuRowView: NSHostingView<MenuRowContent> {
    var highlighted = false {
        didSet { rootView.highlighted = highlighted }
    }

    init(item: NSMenuItem, title: String, detail: String?, symbol: String, tint: NSColor, checked: Bool? = nil) {
        super.init(rootView: MenuRowContent(title: title, detail: detail, symbol: symbol, tint: tint, checked: checked,
            keyEquivalent: item.keyEquivalent, enabled: item.isEnabled, action: {
                guard item.isEnabled, let menu = item.menu else { return }
                let index = menu.index(of: item)
                if index >= 0 { menu.performActionForItem(at: index) }
            }))
        frame = NSRect(x: 0, y: 0, width: 300, height: detail == nil ? 36 : 43)
        setAccessibilityEnabled(item.isEnabled)
    }

    required init(rootView: MenuRowContent) { super.init(rootView: rootView) }
    required init?(coder: NSCoder) { fatalError() }
    override var intrinsicContentSize: NSSize { NSSize(width: 300, height: rootView.detail == nil ? 36 : 43) }
}
