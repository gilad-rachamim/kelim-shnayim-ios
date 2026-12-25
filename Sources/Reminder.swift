import UserNotifications

/// תזכורת לפי יום: בכל יום העלייה שלו. ביום שישי שתי העליות האחרונות. בשבת וביום טוב לא נשלח דבר.
enum Reminder {
    struct Item: Equatable {
        let date: DateComponents
        let title: String
        let body: String
        let id: String
    }

    static func aliyot(weekday: Int) -> [Int] {
        switch weekday {
        case 1...5: return [weekday - 1]
        case 6: return [5, 6]
        default: return []
        }
    }

    /// ימים טובים בארץ ישראל
    static func isYomTov(_ date: Date) -> Bool {
        var hebrew = Calendar(identifier: .hebrew)
        hebrew.locale = Locale(identifier: "en_US_POSIX")
        let c = hebrew.dateComponents([.month, .day], from: date)
        let month = c.month ?? 0, day = c.day ?? 0
        // בלוח העברי של אפל: 1 = תשרי, 8 = ניסן, 10 = סיון
        return (month == 1 && [1, 2, 10, 15, 22].contains(day))
            || (month == 8 && [15, 21].contains(day))
            || (month == 10 && day == 6)
    }

    /// מה יישלח בשלושת השבועות הקרובים (days: 1 = ראשון ... 6 = שישי)
    static func plan(from now: Date, days: Set<Int>, hour: Int, minute: Int) -> [Item] {
        let cal = Calendar(identifier: .gregorian)
        var out: [Item] = []
        for offset in 0..<21 {
            guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)),
                  let tomorrow = cal.date(byAdding: .day, value: 1, to: day) else { continue }
            let weekday = cal.component(.weekday, from: day)
            guard days.contains(weekday), weekday != 7, !isYomTov(day),
                  let week = Library.week(on: day), let reading = Library.reading(week.id) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            // בערב שבת וערב חג לא שולחים אחרי הצהריים
            let eve = weekday == 6 || isYomTov(tomorrow)
            comps.hour = eve && hour >= 12 ? 11 : hour
            comps.minute = minute
            guard let fire = cal.date(from: comps), fire > now else { continue }
            let names = aliyot(weekday: weekday).map { Library.ordinalsOfAliyah[$0] }.joined(separator: " ו")
            out.append(Item(date: comps, title: "פרשת \(reading.name)",
                            body: "היום: עלייה \(names). שניים מקרא ואחד תרגום.", id: Week.iso.string(from: day)))
        }
        return out
    }

    static func refresh() {
        let d = UserDefaults.standard
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard d.bool(forKey: "remindOn") else { return }
        let days = Set((d.string(forKey: "remindDays") ?? "123456").compactMap { $0.wholeNumberValue })
        let hour = d.object(forKey: "remindHour") as? Int ?? 8
        let minute = d.object(forKey: "remindMinute") as? Int ?? 0
        for item in plan(from: Date(), days: days, hour: hour, minute: minute) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            center.add(UNNotificationRequest(identifier: item.id, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: item.date, repeats: false)))
        }
    }

    static func ask(_ done: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }
}
