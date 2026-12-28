// SPDX-License-Identifier: AGPL-3.0-only
import MacHopCore

// Keep the saved layout, Bluetooth model names and lab protocol in their original form.
extension Side {
    var edgeName: String {
        switch self {
        case .left: "左侧"
        case .right: "右侧"
        case .top: "上"
        case .bottom: "下"
        }
    }
}

extension IPhoneScreen {
    var chineseTitle: String {
        switch self {
        case .automatic: "自动识别"
        case .standard: "标准机型（6.1–6.3 英寸）"
        case .large: "Plus、Pro Max 或 Air（6.5–6.9 英寸）"
        case .compact: "小屏机型（5.4–5.8 英寸）"
        case .se: "SE（4.7 英寸）"
        }
    }
}
