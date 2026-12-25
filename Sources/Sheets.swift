import SwiftUI

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0
    private let pages: [(icon: String, title: String, text: String)] = [
        ("books.vertical", "הפרשה על מדף", "שבע העליות של פרשת השבוע, לפי לוח ארץ ישראל. כל הטקסט נמצא בטלפון ועובד בלי אינטרנט."),
        ("circle.grid.3x1.fill", "שלוש הקשות לפסוק", "מקרא, שוב מקרא, ואז תרגום אונקלוס. כל הקשה צובעת נקודה, ובסוף העלייה היא נחתמת. אפשר גם לקרוא עלייה שלמה ברצף."),
        ("bell", "עלייה בכל יום", "אם תרצו, תזכורת יומית תגיד איזו עלייה היום. ההרשאה תתבקש רק כשתפעילו אותה."),
    ]

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button("דלג", action: done).font(.headline)
            }
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: pages[page].icon).font(.system(size: 76)).foregroundStyle(Color.cinnamon)
                        .padding(.top, 40).accessibilityHidden(true)
                    Text(pages[page].title).font(.title.bold()).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(pages[page].text).font(.title3).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            Button {
                if page < pages.count - 1 { page += 1 } else { done() }
            } label: {
                Text(page < pages.count - 1 ? "הבא" : "למדף").font(.title3.bold())
                    .foregroundStyle(Color.onCinnamon).frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(Color.paper)
    }
}

struct ReadingsList: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let current: Week?
    let pick: (String) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(0..<5, id: \.self) { book in
                    Section("חומש \(Library.books[book])") {
                        ForEach(Library.readings.filter { $0.book == book }) { r in
                            Button { pick(r.id) } label: {
                                HStack {
                                    Text(r.name).foregroundStyle(Color.ink)
                                    if r.id == current?.id {
                                        Text("השבוע").font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 2)
                                            .background(Color.pistachio, in: Capsule()).foregroundStyle(Color.ink)
                                    }
                                    Spacer()
                                    if let current, store.complete(r, current.cycle) {
                                        Seal(size: 28)
                                        Text("הושלמה").font(.caption).foregroundStyle(Color.inkSoft)
                                    }
                                }
                            }
                            .accessibilityIdentifier("reading-\(r.id)")
                        }
                    }
                }
            }
            .navigationTitle("כל הפרשות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } } }
        }
    }
}

struct ReminderSettings: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("remindOn") private var on = false
    @AppStorage("remindDays") private var days = "123456"
    @AppStorage("remindHour") private var hour = 8
    @AppStorage("remindMinute") private var minute = 0
    @State private var denied = false
    private let names = ["ראשון", "שני", "שלישי", "רביעי", "חמישי", "שישי"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("תזכורת יומית", isOn: $on)
                    if denied {
                        Text("ההתראות חסומות. אפשר לאשר אותן בהגדרות הטלפון, תחת שם האפליקציה.")
                    }
                } footer: {
                    Text("בשבת וביום טוב לא נשלחות תזכורות. בערב שבת וחג הן מגיעות לפני הצהריים.")
                }
                if on {
                    Section("באיזו שעה") {
                        DatePicker("שעה", selection: time, displayedComponents: .hourAndMinute)
                    }
                    Section("באילו ימים") {
                        ForEach(1...6, id: \.self) { d in
                            Toggle("יום \(names[d - 1]): עלייה \(Reminder.aliyot(weekday: d).map { Library.ordinalsOfAliyah[$0] }.joined(separator: " ו"))",
                                   isOn: day(d))
                        }
                    }
                }
            }
            .navigationTitle("תזכורת לפי יום")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } } }
            .onChange(of: on) { _, value in
                if value {
                    Reminder.ask { ok in
                        if !ok { on = false; denied = true }
                        Reminder.refresh()
                    }
                } else {
                    Reminder.refresh()
                }
            }
            .onDisappear { Reminder.refresh() }
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        } set: {
            hour = Calendar.current.component(.hour, from: $0)
            minute = Calendar.current.component(.minute, from: $0)
        }
    }

    private func day(_ d: Int) -> Binding<Bool> {
        Binding {
            days.contains(String(d))
        } set: { value in
            days = value ? days + String(d) : days.replacingOccurrences(of: String(d), with: "")
        }
    }
}

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("שניים מקרא ואחד תרגום, בחינם, בלי פרסומות ובלי הרשמה. שום מידע לא יוצא מהטלפון.")
                    Text("מיזם הכלים של גילעד רחמים").font(.headline)
                }
                Section("מקורות הטקסט") {
                    Text("מקרא: Tanach with Ta'amei Hamikra, מתוך tanach.us, דרך ספריא (Public Domain).")
                    Text("תרגום אונקלוס לפי התאג׳ התימני, מתוך ויקיטקסט, דרך ספריא (CC BY-SA).")
                    Text("פרשת השבוע וחלוקת העליות בפרשות מחוברות: Hebcal (CC BY 4.0). חלוקת העליות בפרשה יחידה: ספריא.")
                    Link("ספריא", destination: URL(string: "https://www.sefaria.org")!)
                    Link("על רישיון CC BY-SA", destination: URL(string: "https://creativecommons.org/share-your-work/cclicenses/")!)
                }
                Section("כדאי לדעת") {
                    Text("בחלוקת העליות יש הבדלים קלים בין חומשים, ובסדר הקריאה יש מנהגים שונים. בשאלות הלכתיות שאלו רב.")
                    Text("שם ה׳ מוצג בפסוקים כ״יי״.")
                }
            }
            .navigationTitle("אודות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("סגור") { dismiss() } } }
        }
    }
}
