import Foundation

struct VerseRef: Hashable {
    let chapter: Int
    let verse: Int
    var key: String { "\(chapter):\(verse)" }
}

/// קריאה של שבוע: פרשה אחת או שתי פרשות מחוברות
struct Reading: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let book: Int
    /// שבע עליות, כל אחת [פרק, פסוק, פרק, פסוק]
    let aliyot: [[Int]]
}

struct Week: Hashable {
    let date: String
    let id: String

    static let iso: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    var day: Date { Week.iso.date(from: date) ?? Date() }

    /// מחזור הקריאה: שנה עברית. האזינו, וילך וזאת הברכה שבתשרי שייכות למחזור שמסתיים
    var cycle: Int {
        let hebrew = Calendar(identifier: .hebrew)
        let c = hebrew.dateComponents([.year, .month], from: day)
        let closing = c.month == 1 && ["vayeilech", "haazinu", "vzot-haberachah"].contains(id)
        return (c.year ?? 0) - (closing ? 1 : 0)
    }
}

enum Library {
    static let ordinals = ["ראשון", "שני", "שלישי", "רביעי", "חמישי", "שישי", "שביעי"]
    /// "עלייה ראשונה", לעומת "ראשון" על השדרה
    static let ordinalsOfAliyah = ["ראשונה", "שנייה", "שלישית", "רביעית", "חמישית", "שישית", "שביעית"]
    static let books = ["בראשית", "שמות", "ויקרא", "במדבר", "דברים"]

    private static func decode<T: Decodable>(_ name: String, _ type: T.Type) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// [חומש][פרק][פסוק]
    static let torah: [[[String]]] = decode("torah", [[[String]]].self) ?? []
    static let onkelos: [[[String]]] = decode("onkelos", [[[String]]].self) ?? []
    static let readings: [Reading] = decode("parashot", [Reading].self) ?? []

    static let weeks: [Week] = {
        guard let url = Bundle.main.url(forResource: "weeks", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            let c = line.split(separator: "\t").map(String.init)
            return c.count == 2 ? Week(date: c[0], id: c[1]) : nil
        }
    }()

    static func reading(_ id: String) -> Reading? { readings.first { $0.id == id } }

    /// השבת הקרובה לפי לוח ארץ ישראל (שבת עצמה נחשבת)
    static func week(on date: Date) -> Week? {
        let key = Week.iso.string(from: date)
        return weeks.first { $0.date >= key }
    }

    static func verses(_ book: Int, _ range: [Int]) -> [VerseRef] {
        guard range.count == 4, book < torah.count, range[0] <= range[2] else { return [] }
        var out: [VerseRef] = []
        for c in range[0]...range[2] {
            let first = c == range[0] ? range[1] : 1
            let last = c == range[2] ? range[3] : torah[book][c - 1].count
            if first <= last { out += (first...last).map { VerseRef(chapter: c, verse: $0) } }
        }
        return out
    }

    static func verses(_ reading: Reading, aliyah: Int) -> [VerseRef] {
        verses(reading.book, reading.aliyot[aliyah])
    }

    static func allVerses(_ reading: Reading) -> [VerseRef] {
        (0..<reading.aliyot.count).flatMap { verses(reading, aliyah: $0) }
    }

    static func mikra(_ book: Int, _ r: VerseRef, teamim: Bool) -> String {
        Text_.clean(torah[book][r.chapter - 1][r.verse - 1], teamim: teamim)
    }

    static func targum(_ book: Int, _ r: VerseRef) -> String {
        onkelos[book][r.chapter - 1][r.verse - 1]
    }

    static func title(_ book: Int, _ r: VerseRef) -> String {
        "\(books[book]) \(Text_.numeral(r.chapter)), \(Text_.numeral(r.verse))"
    }

    static func hebrewDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .hebrew)
        f.locale = Locale(identifier: "he_IL@numbers=hebr")
        f.dateFormat = "d בMMMM"
        return f.string(from: date)
    }
}

enum Text_ {
    private static let marks = "[\\u0591-\\u05BD\\u05BF\\u05C1\\u05C2\\u05C4\\u05C5\\u05C7\\u034F\\u200D]*"
    private static let name = "\u{05D9}" + marks + "\u{05D4}" + marks + "\u{05D5}" + marks + "\u{05D4}" + marks

    /// בלי סימני פרשה פתוחה/סתומה; שם ה׳ מוצג "יי"; אפשר בלי טעמים
    static func clean(_ raw: String, teamim: Bool) -> String {
        var s = raw.replacingOccurrences(of: "\\s*[\\(\\{][פס][\\)\\}]", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: name, with: "יי", options: .regularExpression)
        if !teamim {
            s = String(String.UnicodeScalarView(s.unicodeScalars.filter { !(0x0591...0x05AF).contains($0.value) && $0.value != 0x05C0 }))
            s = s.replacingOccurrences(of: "  ", with: " ")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// מספר באותיות: 15 = ט״ו, 1 = א׳
    static func numeral(_ n: Int) -> String {
        var rest = n
        var letters = ""
        for (value, letter) in [(400, "ת"), (300, "ש"), (200, "ר"), (100, "ק")] {
            while rest >= value { letters += letter; rest -= value }
        }
        if rest == 15 { letters += "טו"; rest = 0 }
        if rest == 16 { letters += "טז"; rest = 0 }
        let tens = ["", "י", "כ", "ל", "מ", "נ", "ס", "ע", "פ", "צ"]
        let ones = ["", "א", "ב", "ג", "ד", "ה", "ו", "ז", "ח", "ט"]
        letters += tens[rest / 10] + ones[rest % 10]
        if letters.count == 1 { return letters + "׳" }
        return letters.dropLast() + "״" + String(letters.suffix(1))
    }
}
