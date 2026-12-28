// SPDX-License-Identifier: AGPL-3.0-only
import AppKit
import MacHopCore

/// A plain-text report for bug reports: versions, connection state and settings.
/// Safe to post publicly by construction: no device names or identifiers, no keys,
/// no typed text, nothing from the clipboard.
enum Diagnostics {
    /// Everything the report may draw on. The settings include the iPhone's name and
    /// identifier; `render` must never print them.
    struct Facts {
        var version = "?", build = "?"
        var system = "?", architecture = "?", macModel = "?"
        var settings: AppSettings
        var status = "", bluetooth = "", link = ""
        var accessibility = false, capturing = false
        var phoneModel: String?
        var subscribed: [UInt8] = [], required: [UInt8] = []
        var suspended = false, ready = false
        var stats = HIDTransport.Stats()
        var displays: [Display] = []
        var handoffs: [(time: Date, text: String)] = []
    }

    static func copy(_ model: AppModel) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report(model), forType: .string)
    }

    /// Copies the report and opens a new GitHub issue with a short template. The report
    /// goes on the clipboard, never in the address, so nothing leaves the Mac unless the
    /// user pastes it and submits.
    static func reportIssue(_ model: AppModel) {
        copy(model)
        var issue = URLComponents(string: "https://github.com/Dotds/MacHop/issues/new")!
        issue.queryItems = [URLQueryItem(name: "body", value: issueTemplate)]
        if let url = issue.url { NSWorkspace.shared.open(url) }
    }

    private static let issueTemplate = """
        **遇到了什么问题？**


        **你期望的结果是什么？**


        **诊断信息**
        诊断信息已拷贝到剪贴板。请先检查内容，再按需粘贴到下方。

        """

    static func report(_ model: AppModel) -> String { render(facts(model)) }

    static func facts(_ model: AppModel) -> Facts {
        let info = Bundle.main.infoDictionary ?? [:]
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let transport = model.transport
        var facts = Facts(settings: model.settings)
        facts.version = info["CFBundleShortVersionString"] as? String ?? "?"
        facts.build = info["CFBundleVersion"] as? String ?? "?"
        facts.system = "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        #if arch(arm64)
        facts.architecture = "Apple silicon"
        #else
        facts.architecture = "Intel"
        #endif
        facts.macModel = macModel
        facts.status = "\(model.status)"
        facts.bluetooth = "\(model.bluetooth)"
        facts.link = "\(model.link)"
        facts.accessibility = model.accessibilityGranted
        facts.capturing = model.captureRunning
        facts.phoneModel = model.connector.modelIdentifier
        facts.subscribed = transport.subscribedReports.sorted()
        facts.required = transport.profile.requiredInputReportIDs.sorted()
        facts.suspended = transport.isSuspended
        facts.ready = transport.isReady
        facts.stats = transport.stats
        facts.displays = model.displays
        facts.handoffs = model.recentHandoffs
        return facts
    }

    static func render(_ facts: Facts) -> String {
        let settings = facts.settings, session = settings.session, layout = session.layout, stats = facts.stats
        func list(_ ids: [UInt8]) -> String { ids.map(String.init).joined(separator: ", ") }
        let displays = facts.displays.map { "\(Int($0.frame.width))×\(Int($0.frame.height))" }.joined(separator: ", ")
        // Keep protocol identifiers in the report so a maintainer can match them to Bluetooth traces.
        func toggle(_ value: Bool) -> String { value ? "开" : "关" }
        var lines = [
            "MacHop \(facts.version) (\(facts.build)) · 简体中文版",
            "\(facts.system), \(facts.architecture), \(facts.macModel)",
            "",
            "应用状态  \(facts.status)",
            "蓝牙状态  \(facts.bluetooth) · 连接状态  \(facts.link)",
            "辅助功能  \(facts.accessibility ? "已授权" : "未授权") · 输入捕获  \(facts.capturing ? "运行中" : "已停止")",
            "iPhone  \(facts.phoneModel ?? settings.phoneModel ?? "机型未知") · 屏幕  \((settings.screen ?? .automatic).chineseTitle)",
            "已订阅的报告 [\(list(facts.subscribed))] · 需要的报告 [\(list(facts.required))]",
            "已挂起  \(facts.suspended ? "是" : "否") · 已就绪  \(facts.ready ? "是" : "否")",
            "键盘与指针模式  \(settings.profile.rawValue) · MacHop  \(toggle(!settings.paused))",
            "",
            "位置  屏幕\(layout.side.edgeName)边缘 · \(layout.orientation == .portrait ? "竖屏" : "横屏")\(layout.flipped ? "（已翻转）" : "")",
            "大小  \(Int(layout.size)) · 相对位置  \(String(format: "%.2f", layout.edgePosition))",
            "显示器  \(displays)",
            "滚动模式  \(session.scroll.style.rawValue) · 手势  \(toggle(session.phoneGestures))",
            "媒体键  \(toggle(session.mediaKeysToPhone)) · 移入时唤醒  \(toggle(settings.wakesPhone == true))",
            "跨屏阻力  \(Int(session.edgeResistance)) · 指针速度  \(String(format: "%.2f", session.pointerSpeed))",
            "",
            "已发送 \(stats.submitted) 份报告，合并 \(stats.coalesced) 份，背压 \(stats.backpressureEvents) 次，停滞 \(stats.stalls) 次",
        ]
        lines.append(facts.handoffs.isEmpty ? "启动后尚未切换设备。" : "最近的设备切换记录")
        let clock = DateFormatter()
        clock.dateFormat = "HH:mm:ss"
        lines += facts.handoffs.map { "  \(clock.string(from: $0.time)) \($0.text)" }
        return lines.joined(separator: "\n")
    }

    /// The Mac's model identifier, e.g. "Mac17,2".
    static var macModel: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        guard size > 0 else { return "unknown Mac" }
        var bytes = [UInt8](repeating: 0, count: size)
        sysctlbyname("hw.model", &bytes, &size, nil, 0)
        // The system writes a C string: everything up to its terminating zero.
        let model = String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        return model.isEmpty ? "unknown Mac" : model
    }
}
