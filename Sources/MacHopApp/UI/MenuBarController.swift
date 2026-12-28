// SPDX-License-Identifier: AGPL-3.0-only
import AppKit
import Observation
import SwiftUI

/// The menu-bar item: a status line and a few commands. Never activates the app
/// during ordinary use.
final class MenuBarController: NSObject, NSMenuDelegate {
    struct Actions {
        var open: () -> Void
        var guide: () -> Void
        var about: () -> Void
    }

    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let actions: Actions

    init(model: AppModel, actions: Actions) {
        self.model = model
        self.actions = actions
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        trackStatus()
    }

    /// Updates the icon whenever the status changes.
    private func trackStatus() {
        withObservationTracking {
            updateIcon()
        } onChange: { [weak self] in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.trackStatus() } }
        }
    }

    private func updateIcon() {
        let title = StatusText.title(model)
        var dimmed = false
        let image: NSImage?
        switch model.status {
        case .ready, .controlling:
            image = Self.mark
        case .paused, .connecting, .waitingForPhone, .phoneAsleep, .choosePhone, .blocked:
            image = Self.mark
            dimmed = true
        case .needsAccessibility, .bluetoothOff, .bluetoothDenied, .bluetoothUnavailable:
            image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
            image?.isTemplate = true
        }
        image?.accessibilityDescription = "MacHop: \(title)"
        item.button?.image = image
        item.button?.appearsDisabled = dimmed
        item.button?.toolTip = "MacHop — \(title)"
    }

    private static let mark = MacHopMark.menuBarImage()

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        // Control Centre style: a header with an on/off switch, the iPhone as a device row, then commands.
        menu.addItem(hosted(MenuHeader(model: model)))
        menu.addItem(.separator())
        menu.addItem(hosted(MenuDeviceRow(model: model) { [weak self] in
            self?.closeMenu { self?.model.settings.phoneID == nil ? self?.actions.guide() : self?.actions.open() }
        }))
        if let notice = model.notice {
            menu.addItem(hosted(Text(notice).font(.system(size: 11.5)).foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14).padding(.bottom, 4)))
        }
        menu.addItem(.separator())
        // Day to day the menu stays short; Reconnect and the setup guide appear only when
        // they're useful (the guide is always in the window's sidebar).
        var actions = 0
        if model.owner == .phone {
            let back = add("返回 Mac", #selector(returnToMac), to: menu)
            back.keyEquivalent = "\u{1b}"
            back.keyEquivalentModifierMask = [.control, .option, .command]
            actions += 1
        } else if model.status == .ready || model.status == .phoneAsleep && model.settings.wakesPhone == true {
            let jump = add("切换到 \(model.phoneName)", #selector(jumpToPhone), to: menu)
            jump.keyEquivalent = "i"
            jump.keyEquivalentModifierMask = [.control, .option, .command]
            actions += 1
        }
        if model.settings.phoneID != nil, model.status == .connecting || model.status == .waitingForPhone {
            add("重新连接", #selector(reconnect), to: menu)
            actions += 1
        }
        if model.settings.needsSetup {
            add("设置向导…", #selector(showGuide), to: menu)
            actions += 1
        }
        if actions > 0 { menu.addItem(.separator()) }
        add("MacHop 设置…", #selector(showSettings), key: ",", to: menu)
        add("查看中文版更新…", #selector(checkForUpdates), to: menu)
        menu.addItem(.separator())
        add("关于 MacHop", #selector(showAbout), to: menu)
        add("退出 MacHop", #selector(quit), key: "q", to: menu)
    }

    /// A menu item showing a SwiftUI view at the menu's width.
    private func hosted<Content: View>(_ content: Content) -> NSMenuItem {
        let host = NSHostingView(rootView: content.frame(width: Self.menuWidth, alignment: .leading))
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        let item = NSMenuItem()
        item.view = host
        return item
    }

    fileprivate static let menuWidth = 300.0

    /// Closes the menu, then runs `action` (custom rows don't close it themselves).
    private func closeMenu(then action: @escaping () -> Void) {
        item.menu?.cancelTracking()
        DispatchQueue.main.async { MainActor.assumeIsolated { action() } }
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, key: String = "", to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func returnToMac() { model.returnToMac() }
    @objc private func jumpToPhone() { closeMenu { [weak self] in self?.model.jumpToPhone() } }
    @objc private func reconnect() { model.reconnect() }
    @objc private func showSettings() { actions.open() }
    @objc private func showGuide() { actions.guide() }
    @objc private func showAbout() { actions.about() }
    /// Opens the latest release on GitHub in the browser; MacHop itself never goes online.
    @objc private func checkForUpdates() {
        NSWorkspace.shared.open(URL(string: "https://github.com/Dotds/MacHop/releases")!)
    }


    @objc private func quit() { NSApp.terminate(nil) }
}

/// Human-readable status, shared by the menu and the settings window.
enum StatusText {
    static func title(_ model: AppModel) -> String {
        switch model.status {
        case .controlling: "正在控制 \(model.phoneName)"
        case .ready: "已连接到 \(model.phoneName)"
        case .paused: "MacHop 已关闭"
        case .needsAccessibility: "需要辅助功能权限"
        case .bluetoothOff: "蓝牙已关闭"
        case .bluetoothDenied: "需要蓝牙权限"
        case .bluetoothUnavailable: "蓝牙不可用"
        case .choosePhone: "选择你的 iPhone"
        case .connecting: "正在连接 \(model.phoneName)…"
        case .waitingForPhone: "正在等待 \(model.phoneName)…"
        case .phoneAsleep: "\(model.phoneName) 已休眠"
        case .blocked: "当前仅控制 Mac"
        }
    }

    static func detail(_ model: AppModel) -> String {
        let side = model.settings.session.layout.side.edgeName
        switch model.status {
        case .controlling: return "将指针原路移回，或按 ⌃⌥⌘⎋ 返回 Mac。"
        case .ready: return "将指针移出屏幕\(side)边缘，即可控制 iPhone。"
        case .paused: return "键盘和指针当前只控制这台 Mac。"
        case .needsAccessibility: return "请在“系统设置 → 隐私与安全性 → 辅助功能”中允许 MacHop。"
        case .bluetoothOff: return "请打开蓝牙以连接 iPhone。"
        case .bluetoothDenied: return "请在“系统设置 → 隐私与安全性 → 蓝牙”中允许 MacHop。"
        case .bluetoothUnavailable(let message): return message
        case .choosePhone: return "请先选择要连接的 iPhone。"
        case .connecting: return "请将 iPhone 放在附近并保持解锁。"
        case .waitingForPhone: return "已连接 iPhone，正在等待手机启用键盘和指针。"
        case .phoneAsleep:
            return model.settings.wakesPhone == true ? "把指针移到 iPhone 上即可唤醒手机。" : "请先唤醒 iPhone。"
        case .blocked(let reason): return reason
        }
    }
}

/// "MacHop" with a switch that turns it on or off (pauses it), like Control Centre's Wi-Fi menu.
private struct MenuHeader: View {
    let model: AppModel

    var body: some View {
        HStack {
            Text("MacHop 中文版").font(.system(size: 13, weight: .semibold))
            Spacer()
            Toggle("MacHop", isOn: Binding(get: { !model.settings.paused },
                                           set: { on in model.update { $0.paused = !on } }))
                .toggleStyle(MenuSwitchStyle())
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }
}

/// The header's switch, drawn like the system one. MacHop is never the active app
/// while its menu is open, and the system switch draws grey then, even when on; in
/// Control Centre's menus switches are blue when on, so this one is too.
private struct MenuSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Capsule()
            .fill(on ? Color.accentColor : Color.primary.opacity(0.13))
            .frame(width: 44, height: 20)
            .overlay(alignment: on ? .trailing : .leading) {
                Capsule()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: 0.75, y: 0.5)
                    .frame(width: 26, height: 16)
                    .padding(2)
            }
            .animation(.snappy(duration: 0.18), value: on)
            .contentShape(Capsule())
            .onTapGesture { configuration.isOn.toggle() }
            .accessibilityElement()
            .accessibilityLabel("MacHop")
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(on ? "开启" : "关闭")
            .accessibilityAction { configuration.isOn.toggle() }
    }
}

/// The iPhone as a device row: a round icon, its name and its state. Clicking opens MacHop.
private struct MenuDeviceRow: View {
    let model: AppModel
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(active ? Color.accentColor : Color.secondary.opacity(0.18))
                    Image(systemName: "iphone")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(active ? Color.white : Color.secondary)
                }
                .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.settings.phoneID == nil ? "设置你的 iPhone" : model.phoneName)
                        .font(.system(size: 13, weight: .medium))
                    Text(state).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(hovering ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .accessibilityLabel("\(model.phoneName), \(state)")
    }

    private var active: Bool { model.status == .ready || model.status == .controlling }

    private var state: String {
        switch model.status {
        case .controlling: "控制中 · 按 ⌃⌥⌘⎋ 返回 Mac"
        case .ready: "已连接"
        case .paused: "MacHop 已关闭"
        case .connecting, .waitingForPhone: "正在连接…"
        case .phoneAsleep: "已休眠"
        case .choosePhone: "请选择你的 iPhone"
        case .blocked(let reason): reason
        default: StatusText.title(model)
        }
    }
}

extension MenuBarController {
    /// The menu's custom rows above a sample of its items, for off-screen design checks (dry runs).
    static func preview(model: AppModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuHeader(model: model)
            Divider().padding(.vertical, 5).padding(.horizontal, 14)
            MenuDeviceRow(model: model) {}
            Divider().padding(.vertical, 5).padding(.horizontal, 14)
            ForEach(["切换到 \(model.phoneName)", "MacHop 设置…", "查看中文版更新…", "关于 MacHop", "退出 MacHop"],
                    id: \.self) { title in
                Text(title).font(.system(size: 13)).padding(.horizontal, 14).padding(.vertical, 3.5)
            }
        }
        .padding(.vertical, 6)
        .frame(width: menuWidth, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(20)
    }
}
