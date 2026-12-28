// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import SystemConfiguration
import MacHopCore

/// First-run setup, one step at a time: a row of steps, and the current one below it.
/// Each step ticks itself off when MacHop can see it is done; the iPhone-side steps
/// MacHop cannot see ask for a click.
struct SetupGuideView: View {
    let model: AppModel
    let onClose: () -> Void

    enum Step: Int, CaseIterable {
        case bluetooth, accessibility, phone, assistiveTouch, tryIt, gestures
    }

    @State private var assistiveTouchOn = false
    @State private var showingPhones = false
    @State private var gestureStart = ProcessInfo.processInfo.systemUptime
    @State private var gesturesSent: Set<InputSession.PhoneAction> = []
    @State private var openAtLogin = true
    @State private var expanded: Step?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                PageHeader(overline: "MacHop 设置向导",
                           title: requiredDone ? "设置完成" : "连接你的 iPhone",
                           subtitle: "让 Mac 的键盘、鼠标和触控板直接控制身旁的 iPhone。")
                closeButton
            }
            .padding(.horizontal, 40)
            .padding(.top, 44)
            .padding(.bottom, 22)
            Rectangle().fill(Theme.border).frame(height: 1)
            // Sized to fit without scrolling; it only scrolls in a very short window.
            ScrollView {
                VStack(spacing: 22) {
                    stepper
                    if let step = shown { panel(step) } else { finished }
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 24)
            }
            .onChange(of: current) { _, _ in
                // Progress moves on to the next step, even from one that was clicked.
                withAnimation(.snappy) { expanded = nil }
            }
            Rectangle().fill(Theme.border).frame(height: 1)
            footer
        }
        .sheet(isPresented: $showingPhones) {
            PhonePicker(model: model) { showingPhones = false }
        }
        .onChange(of: model.lastPhoneAction?.time) { _, _ in
            if let sent = model.lastPhoneAction, sent.time >= gestureStart { gesturesSent.insert(sent.action) }
            if gesturesSent.isSuperset(of: [.appSwitcher, .notificationCentre]), model.settings.gestureSetup == nil {
                model.update { $0.gestureSetup = .done }
            }
        }
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
        .accessibilityLabel("关闭设置向导")
    }

    private var footer: some View {
        HStack {
            Toggle("登录时打开 MacHop", isOn: $openAtLogin)
            Spacer()
            Button(requiredDone ? "完成" : "稍后设置") {
                if requiredDone {
                    model.update { $0.setupFinished = true }
                    if openAtLogin && !model.launchAtLogin { model.setLaunchAtLogin(true) }
                }
                onClose()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 16)
    }

    /// The steps in a row, ticked when done. Clicking one shows it.
    private var stepper: some View {
        HStack(spacing: 0) {
            ForEach(Step.allCases, id: \.self) { step in
                let done = isDone(step)
                let selected = step == shown
                Button {
                    withAnimation(.snappy) { expanded = step == current ? nil : step }
                } label: {
                    VStack(spacing: 8) {
                        ZStack {
                            Circle().fill(Theme.canvas)
                            Circle().fill(done ? Color.green.opacity(0.16) : selected ? Color.accentColor.opacity(0.16) : Theme.card)
                            Circle().strokeBorder(selected ? Color.accentColor : Theme.border, lineWidth: selected ? 1.5 : 1)
                            Image(systemName: done ? "checkmark" : symbol(step))
                                .font(.system(size: done ? 15 : 16, weight: done ? .bold : .regular))
                                .foregroundStyle(done ? Color.green : selected ? Color.accentColor : Color.secondary)
                        }
                        .frame(width: 40, height: 40)
                        Text(shortTitle(step))
                            .font(.system(size: 12, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? .primary : .secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(step))
                .accessibilityValue(done ? "完成" : optional(step) ? "可选" : "未完成")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        // A line joining the circles, from the first centre to the last.
        .background(alignment: .top) {
            GeometryReader { geometry in
                let inset = geometry.size.width / Double(Step.allCases.count * 2)
                Rectangle().fill(Theme.border).frame(height: 1)
                    .padding(.horizontal, inset)
                    .offset(y: 20)
            }
        }
    }

    private func panel(_ step: Step) -> some View {
        let done = isDone(step)
        return Panel(padding: 24) {
            HStack(spacing: 14) {
                IconTile(symbol: symbol(step), size: 44, tint: done ? .green : .accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(step)).font(.system(size: 17, weight: .semibold))
                    if let summary = summary(step, done: done) {
                        Text(summary).font(.system(size: 12.5)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if done {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(.green)
                        .accessibilityLabel("完成")
                } else if optional(step) {
                    Text("可选").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 10) { detail(step) }
                .padding(.leading, 58)
                .padding(.top, 14)
        }
        .id(step)
        .transition(.opacity)
    }

    /// Everything done, gestures included.
    private var finished: some View {
        let side = model.settings.session.layout.side.edgeName
        return Panel(padding: 24) {
            HStack(spacing: 14) {
                IconTile(symbol: "checkmark", size: 44, tint: .green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacHop 已就绪").font(.system(size: 17, weight: .semibold))
                    Text("将指针移出屏幕\(side)边缘，或按 ⌃⌥⌘I，即可控制 iPhone。按 ⌃⌥⌘⎋ 可随时返回 Mac。")
                        .font(.system(size: 13.5)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Steps

    private var current: Step? { Step.allCases.first { !isDone($0) } }

    /// The step on show: the one clicked, otherwise the first not done yet.
    private var shown: Step? { expanded ?? current }

    private var requiredDone: Bool {
        Step.allCases.filter { !optional($0) }.allSatisfy(isDone)
    }

    private func optional(_ step: Step) -> Bool { step == .gestures }

    private func isDone(_ step: Step) -> Bool {
        switch step {
        case .bluetooth:
            switch model.bluetooth {
            case .waiting, .connected: true
            default: false
            }
        case .accessibility: model.accessibilityGranted
        case .phone: model.settings.phoneID != nil && model.phoneReady
        case .assistiveTouch: assistiveTouchOn || model.settings.hasCrossed == true
        case .tryIt: model.settings.hasCrossed == true
        case .gestures: model.settings.gestureSetup != nil || gesturesSent.isSuperset(of: [.appSwitcher, .notificationCentre])
        }
    }

    private func symbol(_ step: Step) -> String {
        switch step {
        case .bluetooth: "dot.radiowaves.left.and.right"
        case .accessibility: "keyboard"
        case .phone: "iphone"
        case .assistiveTouch: "hand.point.up.left"
        case .tryIt: "cursorarrow.motionlines"
        case .gestures: "hand.draw"
        }
    }

    private func title(_ step: Step) -> String {
        switch step {
        case .bluetooth: "蓝牙"
        case .accessibility: "允许 MacHop 使用键盘、鼠标和触控板"
        case .phone: "你的 iPhone"
        case .assistiveTouch: "辅助触控"
        case .tryIt: "试试跨屏"
        case .gestures: "iPhone 手势"
        }
    }

    private func shortTitle(_ step: Step) -> String {
        switch step {
        case .bluetooth: "蓝牙"
        case .accessibility: "授权"
        case .phone: "iPhone"
        case .assistiveTouch: "辅助触控"
        case .tryIt: "试试跨屏"
        case .gestures: "手势"
        }
    }

    private func summary(_ step: Step, done: Bool) -> String? {
        switch step {
        case .phone where done: "已连接到 \(model.phoneName)"
        case .gestures where model.settings.gestureSetup == .skipped: "已跳过"
        case .gestures where done: "主屏幕、App 切换器和通知中心"
        case .gestures: "用三指手势打开 App 切换器和通知中心"
        default: nil
        }
    }

    @ViewBuilder private func detail(_ step: Step) -> some View {
        switch step {
        case .bluetooth:
            explain("MacHop 通过蓝牙连接到 iPhone，充当外接键盘和鼠标。")
            if model.bluetooth == .off {
                explain("请在 Mac 的控制中心打开蓝牙。")
            } else if model.bluetooth == .unauthorized {
                Button("打开蓝牙设置…") { model.openBluetoothSettings() }
            } else if !isDone(.bluetooth) {
                waiting("正在启动蓝牙…")
            }
        case .accessibility:
            explain("MacHop 需要辅助功能权限，才能把键盘、鼠标和触控板的操作传给 iPhone。它不会记录你输入的内容。")
            if !isDone(.accessibility) {
                Button("前往系统设置授权…") { model.requestAccessibility() }.buttonStyle(.borderedProminent)
            }
        case .phone:
            phoneDetail
        case .assistiveTouch:
            explain("打开辅助触控后，iPhone 会显示指针。请在手机上依次打开以下选项。")
            SettingsPath(parts: ["设置", "辅助功能", "触控", "辅助触控"], then: "打开此开关。")
            if !isDone(.assistiveTouch) {
                Button("已开启") { withAnimation { assistiveTouchOn = true } }.buttonStyle(.borderedProminent)
            }
        case .tryIt:
            let side = model.settings.session.layout.side.edgeName
            explain("将指针移出屏幕\(side)边缘，再原路移回。也可以随时按 ⌃⌥⌘⎋ 返回 Mac。")
            if !isDone(.tryIt) { waiting("等待指针进入 iPhone 屏幕…") }
        case .gestures:
            gesturesDetail
        }
    }

    @ViewBuilder private var phoneDetail: some View {
        if model.settings.phoneID != nil {
            if model.phoneReady {
                Label("已连接到 \(model.phoneName)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                waiting("正在连接 \(model.phoneName)… 请将手机放在附近并保持解锁。")
                HStack {
                    Button("重新连接") { model.reconnect() }
                    Button("选择其他 iPhone…") { showingPhones = true }
                }
            }
        } else {
            explain("请打开 iPhone 的蓝牙，并确认手机与这台 Mac 登录了同一个 Apple 账户。")
            Button("选择你的 iPhone…") { showingPhones = true }.buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder private var gesturesDetail: some View {
        explain("指针在 iPhone 上时，在 Mac 触控板上用三指向上轻扫即可返回主屏幕。再花约一分钟设置另外两个手势，就能打开 App 切换器和通知中心。")
        explain(model.owner == .phone ? "请在 iPhone 上依次打开以下选项。" : "先将指针移到 iPhone 上，再在手机上依次打开以下选项。")
        // Screenshots show a generic name, not this Mac's.
        let macName = model.demo ? "MacBook Pro" : Self.macName
        SettingsPath(parts: ["设置", "辅助功能", "触控", "辅助触控", "设备", macName,
                             "自定其他按钮"])
        VStack(alignment: .leading, spacing: 8) {
            gestureStep(.appSwitcher, "用三指向上轻扫，停顿后再抬起手指，然后选择**App 切换器**。")
            gestureStep(.notificationCentre, "再次轻点“自定其他按钮”，用三指向下轻扫，然后选择**通知中心**。")
        }
        HStack {
            if model.settings.gestureSetup == nil {
                Button("已设置") { withAnimation { model.update { $0.gestureSetup = .done } } }
                Button("跳过") { withAnimation { model.update { $0.gestureSetup = .skipped } } }
            }
            if !gesturesSent.isEmpty || model.settings.gestureSetup != nil {
                Button("重新设置") {
                    model.update { $0.gestureSetup = nil }
                    gesturesSent = []
                    gestureStart = ProcessInfo.processInfo.systemUptime
                }
            }
        }
    }

    private func gestureStep(_ action: InputSession.PhoneAction, _ text: LocalizedStringKey) -> some View {
        let sent = gesturesSent.contains(action) || model.settings.gestureSetup == .done
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: sent ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(sent ? Color.green : Color.secondary)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(sent ? "已发送" : "等待操作")
    }

    // MARK: Pieces

    private func explain(_ text: String) -> some View {
        Text(text).font(.system(size: 13.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func waiting(_ text: String) -> some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text(text).font(.system(size: 13.5)).foregroundStyle(.secondary)
        }
    }

    /// The Mac's name as the iPhone lists it under AssistiveTouch → Devices.
    static let macName: String = (SCDynamicStoreCopyComputerName(nil, nil) as String?) ?? "你的 Mac"
}
