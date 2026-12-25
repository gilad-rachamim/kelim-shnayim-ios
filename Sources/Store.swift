import SwiftUI

/// ההתקדמות נשמרת רק בטלפון: מחזור/קריאה -> פסוק -> כמה מתוך שלוש ההקשות
final class Store: ObservableObject {
    @Published private(set) var marks: [String: [String: Int]] = [:]
    private let defaultsKey = "marks"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode([String: [String: Int]].self, from: data) {
            marks = saved
        }
    }

    private func bucket(_ reading: Reading, _ cycle: Int) -> String { "\(cycle)/\(reading.id)" }

    func count(_ reading: Reading, _ cycle: Int, _ ref: VerseRef) -> Int {
        marks[bucket(reading, cycle)]?[ref.key] ?? 0
    }

    func set(_ value: Int, _ reading: Reading, _ cycle: Int, _ refs: [VerseRef]) {
        var b = marks[bucket(reading, cycle)] ?? [:]
        for r in refs { b[r.key] = min(3, max(0, value)) }
        marks[bucket(reading, cycle)] = b
        if let data = try? JSONEncoder().encode(marks) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    func done(_ reading: Reading, _ cycle: Int, _ refs: [VerseRef]) -> Int {
        refs.filter { count(reading, cycle, $0) >= 3 }.count
    }

    func complete(_ reading: Reading, _ cycle: Int) -> Bool {
        let all = Library.allVerses(reading)
        return !all.isEmpty && done(reading, cycle, all) == all.count
    }
}
