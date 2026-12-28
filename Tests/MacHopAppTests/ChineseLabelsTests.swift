// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import MacHopCore
@testable import MacHopApp

@MainActor
@Suite("Simplified Chinese interface")
struct ChineseLabelsTests {
    @Test("All four edges read naturally and keep their saved identifiers")
    func placement() throws {
        let labels: [Side: String] = [.left: "左侧边缘", .right: "右侧边缘", .top: "上边缘", .bottom: "下边缘"]
        for side in Side.allCases {
            #expect(side.edgeName + "边缘" == labels[side])
            let data = try JSONEncoder().encode(side)
            #expect(try JSONDecoder().decode(Side.self, from: data) == side)
        }
        #expect(Side(rawValue: "right") == .right)
    }

    @Test("Each iPhone screen size has a distinct Chinese label")
    func screenChoices() {
        let titles = IPhoneScreen.allCases.map { $0.chineseTitle }
        #expect(Set(titles).count == IPhoneScreen.allCases.count)
        #expect(IPhoneScreen.automatic.chineseTitle == "自动识别")
        for screen in IPhoneScreen.allCases where screen != .automatic {
            #expect(screen.chineseTitle.contains("英寸"))
        }
    }
}
