import XCTest
@testable import FeatureChat

/// The server's Chinese notices said again in the app's language (English under test).
final class ChatNoticeWordingTests: XCTestCase {
    private let a = "[@JunNg-VN-Flutter](@#12)", b = "[@Dyno-VN-Flutter](@#34)", c = "[@Victor_Tran-VN-Flutter (98)](@#56)"

    func testGroupNoticesAreRead() {
        XCTAssertEqual(ChatNoticeWording.parseGroup("\(a) 邀请 \(b)、\(c) 加入了讨论组。"), .invited(by: a, members: [b, c]))
        XCTAssertEqual(ChatNoticeWording.parseGroup("\(c) 退出了当前讨论组。"), .left(c))
        XCTAssertEqual(ChatNoticeWording.parseGroup("\(a) 解散了当前讨论组。"), .dismissed(a))
        XCTAssertEqual(ChatNoticeWording.parseGroup("\(a) 创建了讨论组 Luci-VN-Flutter, Long-VN-Flutter。"),
                       .created(by: a, name: "Luci-VN-Flutter, Long-VN-Flutter"))
        XCTAssertEqual(ChatNoticeWording.parseGroup("\(a) 将讨论组名称更改为 BotWeeklyReport。"), .renamed(by: a, name: "BotWeeklyReport"))
        XCTAssertNil(ChatNoticeWording.parseGroup("hello 邀请 everyone"))
    }

    func testGroupNoticesAreSaidInTheAppsLanguageWithTheirMentions() {
        XCTAssertEqual(ChatNoticeWording.group("\(a) 邀请 \(b)、\(c) 加入了讨论组。"), "\(a) added \(b), \(c) to the group")
        XCTAssertEqual(ChatNoticeWording.group("\(a) 将讨论组名称更改为 BotWeeklyReport。"), "\(a) renamed the group to BotWeeklyReport")
        XCTAssertEqual(ChatNoticeWording.group("see you"), "see you", "any other text is left as it came")
    }

    func testZenTaoTitlesAreSaidInTheAppsLanguage() {
        XCTAssertEqual(ChatNoticeWording.parseTitle("Grizz_VN_Test 指派了2个Bug"),
                       ChatNoticeWording.Title(name: "Grizz_VN_Test", verb: "assigned", count: 2, kind: .bug))
        XCTAssertEqual(ChatNoticeWording.title("Grizz_VN_Test 指派了2个Bug"), "Grizz_VN_Test assigned 2 bugs")
        XCTAssertEqual(ChatNoticeWording.title("Victor_Tran-VN-Flutter (98) 创建了1个任务"), "Victor_Tran-VN-Flutter (98) created 1 task")
        XCTAssertEqual(ChatNoticeWording.title("zizi 激活了1个Bug"), "zizi activated 1 bug")
        XCTAssertEqual(ChatNoticeWording.title("Thanh assigned Bug"), "Thanh assigned Bug", "an English title stays")
        XCTAssertEqual(ChatNoticeWording.sender("禅道项目管理"), "ZenTao")
        XCTAssertEqual(ChatNoticeWording.sender("Xuanbot"), "Xuanbot")
    }
}
