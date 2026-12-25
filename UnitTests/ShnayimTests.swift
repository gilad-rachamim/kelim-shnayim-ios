import XCTest
@testable import Shnayim

final class ShnayimTests: XCTestCase {
    /// מספר הפסוקים בכל פרשה, מדפי הפרשה באתר הכלים (מקור נפרד מהקוד שבונה את הנתונים)
    private let expected: [String: Int] = [
        "bereshit": 146, "noach": 153, "lech-lecha": 126, "vayera": 147, "chayei-sara": 105, "toldot": 106,
        "vayetzei": 148, "vayishlach": 153, "vayeshev": 112, "miketz": 146, "vayigash": 106, "vayechi": 85,
        "shemot": 124, "vaera": 121, "bo": 106, "beshalach": 116, "yitro": 75, "mishpatim": 118, "terumah": 96,
        "tetzaveh": 101, "ki-tisa": 139, "vayakhel": 122, "pekudei": 92,
        "vayikra": 111, "tzav": 97, "shmini": 91, "tazria": 67, "metzora": 90, "achrei-mot": 80, "kedoshim": 64,
        "emor": 124, "behar": 57, "bechukotai": 78,
        "bamidbar": 159, "nasso": 176, "behaalotcha": 136, "shlach": 119, "korach": 95, "chukat": 87, "balak": 104,
        "pinchas": 168, "matot": 112, "masei": 132,
        "devarim": 105, "vaetchanan": 122, "eikev": 111, "reeh": 126, "shoftim": 97, "ki-teitzei": 110,
        "ki-tavo": 122, "nitzavim": 40, "vayeilech": 30, "haazinu": 52, "vzot-haberachah": 41,
    ]

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testFullTorahTextIsBundled() {
        XCTAssertEqual(Library.torah.map { $0.reduce(0) { $0 + $1.count } }, [1533, 1210, 859, 1288, 956])
        XCTAssertEqual(Library.onkelos.map { $0.map(\.count) }, Library.torah.map { $0.map(\.count) })
        XCTAssertFalse(Library.torah.joined().joined().contains { $0.isEmpty })
        XCTAssertFalse(Library.onkelos.joined().joined().contains { $0.isEmpty })
    }

    func testVerseCountPerParasha() {
        XCTAssertEqual(expected.count, 54)
        for (id, count) in expected {
            guard let reading = Library.reading(id) else { XCTFail("missing \(id)"); continue }
            XCTAssertEqual(Library.allVerses(reading).count, count, id)
        }
        XCTAssertEqual(expected.values.reduce(0, +), 5846)
    }

    func testAliyotCoverEveryReadingWithoutGaps() {
        XCTAssertEqual(Library.readings.count, 60)
        for reading in Library.readings {
            XCTAssertEqual(reading.aliyot.count, 7, reading.id)
            let all = Library.allVerses(reading)
            XCTAssertEqual(Set(all).count, all.count, "overlap \(reading.id)")
            let range = [reading.aliyot[0][0], reading.aliyot[0][1], reading.aliyot[6][2], reading.aliyot[6][3]]
            XCTAssertEqual(all, Library.verses(reading.book, range), "gap \(reading.id)")
            if reading.id.contains("+") {
                let parts = reading.id.split(separator: "+").map { expected[String($0)] ?? 0 }
                XCTAssertEqual(all.count, parts.reduce(0, +), reading.id)
            }
        }
    }

    func testWeeklyParashaInIsrael() {
        func id(_ date: String) -> String? { Library.week(on: Week.iso.date(from: date)!)?.id }
        XCTAssertEqual(id("2026-12-25"), "vayechi")
        XCTAssertEqual(id("2026-12-26"), "vayechi", "on Shabbat itself")
        XCTAssertEqual(id("2026-12-27"), "shemot")
        XCTAssertEqual(id("2026-03-10"), "vayakhel+pekudei")
        // אחרי שבועות ארץ ישראל מקדימה את חוץ לארץ
        XCTAssertEqual(id("2026-05-30"), "behaalotcha")
        XCTAssertEqual(id("2026-09-25"), "vzot-haberachah")
        XCTAssertEqual(id("2026-10-05"), "bereshit")
        XCTAssertTrue(Library.weeks.allSatisfy { Library.reading($0.id) != nil })
    }

    func testCycleSpansTishrei() {
        XCTAssertEqual(Week(date: "2026-09-19", id: "haazinu").cycle, 5786)
        XCTAssertEqual(Week(date: "2026-10-03", id: "vzot-haberachah").cycle, 5786)
        XCTAssertEqual(Week(date: "2026-10-10", id: "bereshit").cycle, 5787)
        XCTAssertEqual(Week(date: "2026-12-26", id: "vayechi").cycle, 5787)
    }

    func testTextCleaning() {
        let first = Library.mikra(0, VerseRef(chapter: 1, verse: 1), teamim: false)
        XCTAssertEqual(first.split(separator: " ").count, 7)
        XCTAssertFalse(first.unicodeScalars.contains { (0x0591...0x05AF).contains($0.value) })
        XCTAssertTrue(Library.mikra(0, VerseRef(chapter: 1, verse: 1), teamim: true).unicodeScalars.contains { (0x0591...0x05AF).contains($0.value) })
        XCTAssertFalse(Library.mikra(0, VerseRef(chapter: 1, verse: 5), teamim: true).contains("(פ)"))
        XCTAssertTrue(Library.mikra(0, VerseRef(chapter: 2, verse: 4), teamim: true).contains("יי"))
    }

    func testHebrewNumerals() {
        XCTAssertEqual([1, 15, 16, 20, 31, 176].map(Text_.numeral), ["א׳", "ט״ו", "ט״ז", "כ׳", "ל״א", "קע״ו"])
    }

    func testRemindersSkipShabbatAndYomTov() {
        let now = Week.iso.date(from: "2026-12-25")!
        let plan = Reminder.plan(from: now, days: [1, 2, 3, 4, 5, 6], hour: 20, minute: 0)
        XCTAssertFalse(plan.isEmpty)
        XCTAssertFalse(plan.contains { $0.id == "2026-12-26" }, "Shabbat")
        XCTAssertEqual(plan.first { $0.id == "2027-01-01" }?.date.hour, 11, "Friday moves to the morning")
        XCTAssertTrue(plan.first { $0.id == "2026-12-27" }?.title.contains("שמות") ?? false)
        // ראש השנה תשפ״ז: 12.9.2026 ו-13.9.2026
        let tishrei = Reminder.plan(from: Week.iso.date(from: "2026-09-11")!, days: [1, 2, 3, 4, 5, 6], hour: 20, minute: 0)
        XCTAssertFalse(tishrei.contains { $0.id == "2026-09-13" }, "Rosh Hashana")
        XCTAssertTrue(tishrei.contains { $0.id == "2026-09-14" })
    }

    func testProgressCapsAtThree() {
        let store = Store()
        let reading = Library.reading("vayechi")!
        let verse = Library.verses(reading, aliyah: 0)[0]
        store.set(9, reading, 1, [verse])
        XCTAssertEqual(store.count(reading, 1, verse), 3)
        store.set(0, reading, 1, [verse])
        XCTAssertEqual(store.count(reading, 1, verse), 0)
    }
}
