// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import MacHopCore

/// Which page the main window shows. Shared with the app delegate so the menu
/// bar can open a particular page or the setup guide.
@Observable
final class Navigation {
    enum Page: Hashable, CaseIterable {
        case phone, gestures, scrolling, settings
    }

    var page: Page = .phone
    var showingSetup = false
}

/// MacHop's window: a sidebar of pages, and the setup guide in place of the page when open.
struct MainView: View {
    let model: AppModel
    @Bindable var navigation: Navigation
    var showAbout: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(model: model, navigation: navigation, showAbout: showAbout)
                .frame(width: 250)
            Rectangle().fill(Theme.border).frame(width: 1)
            Group {
                if navigation.showingSetup {
                    SetupGuideView(model: model) { navigation.showingSetup = false }
                } else {
                    page
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.canvas)
        }
        .frame(minWidth: 860, minHeight: 600)
        .ignoresSafeArea()
    }

    @ViewBuilder private var page: some View {
        switch navigation.page {
        case .phone: PhonePage(model: model)
        case .gestures: GesturesPage(model: model) { navigation.showingSetup = true }
        case .scrolling: ScrollingPage(model: model)
        case .settings: SettingsPage(model: model)
        }
    }
}

// MARK: Sidebar

private struct Sidebar: View {
    let model: AppModel
    @Bindable var navigation: Navigation
    let showAbout: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer().frame(height: 46)
            header.padding(.horizontal, 18).padding(.bottom, 22)
            item(.phone, "我的 iPhone", "iphone")
            item(.gestures, "手势", "hand.draw")
            item(.scrolling, "滚动", "arrow.up.and.down")
            item(.settings, "设置", "gearshape")
            Spacer()
            Rectangle().fill(Theme.border).frame(height: 1).padding(.horizontal, 22).padding(.bottom, 10)
            link("设置向导", "checklist") {
                navigation.showingSetup = true
            }
            link("关于 MacHop", "info.circle", action: showAbout)
            Text("简体中文版 · \(Self.version)")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, 18)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.sidebar)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(LinearGradient(colors: [Color(red: 0.36, green: 0.55, blue: 1), Color(red: 0.42, green: 0.3, blue: 0.95)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "iphone").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
            VStack(alignment: .leading, spacing: 3) {
                Text("当前设备").font(.system(size: 11, weight: .semibold)).tracking(1.6).foregroundStyle(.secondary)
                Text(model.settings.phoneID == nil ? "未设置" : model.phoneName)
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle().fill(model.statusColour).frame(width: 7, height: 7)
                    Text(shortStatus).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var shortStatus: String {
        switch model.status {
        case .controlling: "控制中"
        case .ready: "已连接"
        case .paused: "关闭"
        case .connecting, .waitingForPhone: "正在连接…"
        case .phoneAsleep: "已休眠"
        case .choosePhone: "未设置"
        case .blocked: "已暂停"
        default: "需要处理"
        }
    }

    private func item(_ page: Navigation.Page, _ title: String, _ symbol: String) -> some View {
        let selected = page == navigation.page && !navigation.showingSetup
        return Button {
            navigation.showingSetup = false
            navigation.page = page
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 15)).frame(width: 22)
                Text(title).font(.system(size: 15, weight: selected ? .medium : .regular))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(selected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .shadow(color: selected ? .black.opacity(0.05) : .clear, radius: 2, y: 1)
            .overlay(alignment: .leading) {
                if selected {
                    Capsule().fill(Color.accentColor).frame(width: 3, height: 26).offset(x: -8)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? .primary : .secondary)
        .padding(.horizontal, 14)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func link(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 15)).frame(width: 22)
                Text(title).font(.system(size: 14))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
    }

    static let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
}

// MARK: Page frame

/// The common page layout: header, a hairline, then content on the canvas.
private struct PageFrame<Content: View>: View {
    let overline: String
    let title: String
    var subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(overline: overline, title: title, subtitle: subtitle)
                .padding(.horizontal, 40)
                .padding(.top, 44)
                .padding(.bottom, 22)
            Rectangle().fill(Theme.border).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) { content }
                    .padding(.horizontal, 40)
                    .padding(.vertical, 26)
            }
        }
    }
}

private func sectionTitle(_ text: String) -> some View {
    Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 4)
}

// MARK: My iPhone

private struct PhonePage: View {
    let model: AppModel
    @State private var showingPhones = false

    var body: some View {
        PageFrame(overline: "设备位置",
                  title: model.settings.phoneID == nil ? "连接你的 iPhone" : model.phoneName,
                  subtitle: StatusText.detail(model)) {
            Panel(padding: 0) {
                DeviceStage(displays: model.displays, layout: model.settings.session.layout, status: model.stageState) { layout in
                    model.update { $0.session.layout = layout }
                }
                .frame(height: 180)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .accessibilityLabel("排列 Mac 显示器和 iPhone 的位置")
                .accessibilityValue(arrangementDescription)
                .accessibilityActions {
                    Button("将 iPhone 放在屏幕左侧") { model.update { $0.session.layout.side = .left } }
                    Button("将 iPhone 放在屏幕右侧") { model.update { $0.session.layout.side = .right } }
                    Button("将 iPhone 放在屏幕上方") { model.update { $0.session.layout.side = .top } }
                    Button(model.settings.session.layout.side.isHorizontal ? "向左移动 iPhone" : "向上移动 iPhone") { nudge(-0.1) }
                    Button(model.settings.session.layout.side.isHorizontal ? "向右移动 iPhone" : "向下移动 iPhone") { nudge(0.1) }
                }
                Text("拖动图中的 iPhone，让它的位置与桌上的手机一致。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                Rectangle().fill(Theme.border).frame(height: 1).padding(.top, 10)
                HStack(spacing: 10) {
                    StatusPill(text: StatusText.title(model), colour: model.statusColour)
                    if let notice = model.notice {
                        Text(notice).font(.system(size: 12.5)).foregroundStyle(.orange).lineLimit(2)
                    }
                    Spacer()
                    // The connection lives here too: which iPhone, and what to do in this state.
                    if model.settings.phoneID != nil { Button("更换 iPhone…") { showingPhones = true } }
                    primaryActions
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            Panel { ArrangementControls(model: model) }
        }
        .sheet(isPresented: $showingPhones) {
            PhonePicker(model: model) { showingPhones = false }
        }
    }

    private func nudge(_ amount: Double) {
        model.update { $0.session.layout.edgePosition = min(1, max(0, $0.session.layout.edgePosition + amount)) }
    }

    private var arrangementDescription: String {
        let layout = model.settings.session.layout
        let percent = Int(layout.edgePosition * 100)
        switch layout.side {
        case .top: return "iPhone 位于屏幕上方，距左边缘 \(percent)%"
        case .bottom: return "iPhone 位于屏幕下方，距左边缘 \(percent)%"
        case .left, .right: return "iPhone 位于屏幕\(layout.side.edgeName)，距上边缘 \(percent)%"
        }
    }

    @ViewBuilder private var primaryActions: some View {
        switch model.status {
        case .needsAccessibility: Button("授予权限…") { model.requestAccessibility() }.buttonStyle(.borderedProminent)
        case .bluetoothDenied: Button("打开蓝牙设置…") { model.openBluetoothSettings() }
        case .controlling: Button("返回 Mac") { model.returnToMac() }
        case .connecting, .waitingForPhone: Button("重新连接") { model.reconnect() }
        case .paused: Button("开启") { model.togglePause() }.buttonStyle(.borderedProminent)
        case .choosePhone: Button("选择 iPhone…") { showingPhones = true }.buttonStyle(.borderedProminent)
        default: Button("关闭") { model.togglePause() }
        }
    }
}

/// What the drawing doesn't set: the iPhone's size and orientation, pointer speed and edge resistance.
struct ArrangementControls: View {
    let model: AppModel

    var body: some View {
        SettingRow(symbol: "iphone", title: "iPhone 机型",
                   detail: "按机型显示手机屏幕的大小和比例。") {
            Picker("iPhone 机型", selection: Binding(get: { model.settings.screen ?? .automatic },
                                                      set: { model.setScreen($0) })) {
                ForEach(IPhoneScreen.allCases, id: \.self) { choice in
                    Text(choice == .automatic ? model.detectedModelName.map { "自动识别（\($0)）" } ?? choice.chineseTitle
                                              : choice.chineseTitle).tag(choice)
                }
            }
            .labelsHidden().frame(width: 250)
        }
        RowDivider()
        SettingRow(symbol: "rectangle.portrait.rotate", title: "屏幕方向",
                   detail: "让图中的灵动岛与手机朝向一致。") {
            HStack(spacing: 8) {
                Picker("屏幕方向", selection: model.binding(\.session.layout.orientation)) {
                    Text("竖屏").tag(Orientation.portrait)
                    Text("横屏").tag(Orientation.landscape)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 190)
                Button {
                    withAnimation(.snappy) { model.update { $0.session.layout.flipped.toggle() } }
                } label: {
                    Label("翻转", systemImage: "arrow.triangle.2.circlepath")
                }
                .help("将图中的 iPhone 旋转 180°")
            }
        }
        RowDivider()
        SettingRow(symbol: "cursorarrow.motionlines", title: "iPhone 指针速度",
                   detail: "调整指针在手机屏幕上的移动速度。") {
            SpeedSlider(speed: model.binding(\.session.pointerSpeed), range: SessionSettings.pointerSpeedRange)
                .frame(width: 250)
        }
        RowDivider()
        SettingRow(symbol: "hand.raised", title: "跨屏阻力", detail: "阻力越大，越不容易误切换到手机。") {
            Picker("跨屏阻力", selection: model.binding(\.session.edgeResistance)) {
                Text("无").tag(0.0)
                Text("低").tag(6.0)
                Text("中").tag(18.0)
                Text("高").tag(40.0)
            }
            .pickerStyle(.segmented).labelsHidden().frame(width: 250)
        }
    }
}

// MARK: Gestures

private struct GesturesPage: View {
    let model: AppModel
    let openSetup: () -> Void

    var body: some View {
        PageFrame(overline: "触控板", title: "iPhone 手势",
                  subtitle: "控制 iPhone 时，在 Mac 触控板上用三指轻扫。") {
            HStack(spacing: 16) {
                tile("arrow.up", "主屏幕", "向上轻扫")
                tile("rectangle.stack", "App 切换器", "向上轻扫并稍作停留")
                tile("bell", "通知中心", "向下轻扫")
            }
            .opacity(model.settings.session.phoneGestures ? 1 : 0.45)
            Panel {
                SettingRow(symbol: "hand.draw", title: "iPhone 手势",
                           detail: "控制 iPhone 时，Mac 的调度中心手势始终停用。") {
                    Toggle("iPhone 手势", isOn: model.binding(\.session.phoneGestures)).toggleStyle(.switch).labelsHidden()
                }
                RowDivider()
                SettingRow(symbol: "checklist", title: "在 iPhone 上设置手势",
                           detail: "返回主屏幕的手势可以直接用。打开 App 切换器和通知中心的手势需在手机上设置一次，跟随向导约一分钟即可完成。") {
                    Button("开始设置…", action: openSetup)
                }
            }
        }
    }

    private func tile(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IconTile(symbol: symbol, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 17, weight: .medium))
                Text(subtitle).font(.system(size: 13.5)).foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Theme.border))
    }
}

// MARK: Scrolling

private struct ScrollingPage: View {
    let model: AppModel

    var body: some View {
        let style = model.settings.session.scroll.style
        PageFrame(overline: "触控板", title: "滚动",
                  subtitle: "选择在 Mac 触控板上用双指滑动时，iPhone 如何滚动页面。") {
            Panel {
                choice(.drag, symbol: "hand.point.up.left.and.text", title: "拖动",
                       detail: "模拟手指拖动，页面平滑滚动，指针随页面一起移动。")
                RowDivider()
                choice(.wheel, symbol: "computermouse", title: "滚轮",
                       detail: "指针保持不动，页面分步滚动。从屏幕底部向上轻扫可返回主屏幕。")
                RowDivider()
                choice(.off, symbol: "nosign", title: "关闭",
                       detail: "关闭双指滚动。按住鼠标按键并拖动即可滚动页面。")
            }
            Panel {
                Group {
                    SettingRow(symbol: "speedometer", title: "滚动速度") {
                        SpeedSlider(speed: model.binding(\.session.scroll.speed), range: 0.25...4)
                            .frame(width: 250)
                    }
                    RowDivider()
                    SettingRow(symbol: "arrow.up.arrow.down", title: "反转 iPhone 的滚动方向") {
                        Toggle("反转方向", isOn: model.binding(\.session.scroll.reversed)).toggleStyle(.switch).labelsHidden()
                    }
                    if style == .drag {
                        RowDivider()
                        SettingRow(symbol: "arrow.left.and.right", title: "横向滚动") {
                            Toggle("横向滚动", isOn: model.binding(\.session.scroll.horizontal)).toggleStyle(.switch).labelsHidden()
                        }
                    }
                }
                .disabled(style == .off)
                .opacity(style == .off ? 0.5 : 1)
            }
        }
    }

    /// One way of scrolling, chosen by clicking anywhere on its row.
    private func choice(_ value: ScrollStyle, symbol: String, title: String, detail: String) -> some View {
        let selected = model.settings.session.scroll.style == value
        return Button {
            model.update { $0.session.scroll.style = value }
        } label: {
            SettingRow(symbol: symbol, title: title, detail: detail) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: Settings

private struct SettingsPage: View {
    let model: AppModel
    @State private var showingAdvanced = false

    var body: some View {
        PageFrame(overline: "MacHop", title: "设置") {
            Panel {
                SettingRow(symbol: "power", title: "登录时打开") {
                    Toggle("登录时打开", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                        .toggleStyle(.switch).labelsHidden()
                }
                RowDivider()
                // On means on, matching the switch in the menu bar.
                SettingRow(symbol: "power.circle", title: "用这台 Mac 控制 iPhone",
                           detail: "关闭后，键盘、鼠标和触控板只控制 Mac。") {
                    Toggle("用这台 Mac 控制 iPhone", isOn: Binding(get: { !model.settings.paused },
                                                   set: { on in model.update { $0.paused = !on } }))
                        .toggleStyle(.switch).labelsHidden()
                }
                RowDivider()
                // Part of controlling the iPhone: greyed out while that's off, keeping its value.
                SettingRow(symbol: "moon.zzz", title: "指针移入时唤醒 iPhone",
                           detail: "关闭后，需先唤醒 iPhone 才能跨屏。") {
                    Toggle("唤醒 iPhone", isOn: Binding(get: { model.settings.wakesPhone == true },
                                                             set: { on in model.update { $0.wakesPhone = on } }))
                        .toggleStyle(.switch).labelsHidden()
                }
                .disabled(model.settings.paused)
                .opacity(model.settings.paused ? 0.45 : 1)
                RowDivider()
                SettingRow(symbol: "speaker.wave.2", title: "用音量键和媒体键控制 iPhone",
                           detail: "指针在手机上时，音量、静音和播放键会控制 iPhone。") {
                    Toggle("媒体键", isOn: model.binding(\.session.mediaKeysToPhone)).toggleStyle(.switch).labelsHidden()
                }
                RowDivider()
                SettingRow(symbol: "arrow.left.arrow.right", title: "在 Mac 和 iPhone 之间切换",
                           detail: "随时按 ⌃⌥⌘⎋ 即可返回 Mac。") {
                    KeyCaps(keys: "⌃⌥⌘I")
                }
                if !model.accessibilityGranted {
                    RowDivider()
                    SettingRow(symbol: "lock", title: "需要辅助功能权限") {
                        Button("前往授权…") { model.requestAccessibility() }
                    }
                }
            }
            sectionTitle("高级")
            Panel {
                SettingRow(symbol: "keyboard", title: "键盘与指针模式",
                           detail: "切换后会重新连接。建议使用已在 iPhone 上测试过的兼容模式。") {
                    Picker("输入模式", selection: model.binding(\.profile)) {
                        Text("兼容模式").tag(HIDProfile.Variant.compatibility)
                        Text("标准模式").tag(HIDProfile.Variant.standard)
                        Text("相对指针").tag(HIDProfile.Variant.relative)
                    }
                    .labelsHidden().frame(width: 170)
                }
                RowDivider()
                SettingRow(symbol: "chart.bar", title: "诊断信息",
                           detail: "用于反馈问题，不包含设备名称、按键或输入内容。") {
                    DiagnosticsButtons(model: model)
                }
            }
        }
    }
}

/// Copy the diagnostics report (no names, keys or text), or copy it and open a new GitHub issue.
private struct DiagnosticsButtons: View {
    let model: AppModel
    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Button(copied ? "已拷贝" : "拷贝") {
                Diagnostics.copy(model)
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
            }
            .help("拷贝版本、连接状态和设置信息，方便反馈问题。" +
                  "不包含设备名称、按键或输入内容。")
            Button("反馈问题…") { Diagnostics.reportIssue(model) }
                .help("拷贝诊断信息并打开 GitHub 反馈页面，供你粘贴。")
        }
    }
}

/// A keyboard shortcut, shown as a key cap.
private struct KeyCaps: View {
    let keys: String

    var body: some View {
        Text(keys).font(.system(size: 14, weight: .medium)).monospaced()
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Theme.tile, in: RoundedRectangle(cornerRadius: 7))
    }
}

extension AppModel {
    /// A binding that writes through `update`, so every change is saved and applied.
    func binding<Value>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(get: { self.settings[keyPath: keyPath] }, set: { value in self.update { $0[keyPath: keyPath] = value } })
    }
}
