import SwiftUI

struct Spot: Hashable {
    let id: String
    let aliyah: Int
}

struct ShelfView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var path: [Spot] = []
    @State private var chosen: String?
    @State private var sheet: Page?
    @State private var today = Hooks.today

    enum Page: String, Identifiable {
        case list, reminder, about
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let week = Library.week(on: today), let reading = Library.reading(chosen ?? week.id) {
                    content(reading, week)
                } else {
                    Text("הלוח שבאפליקציה הסתיים. עדכנו את האפליקציה.").padding()
                }
            }
            .background(Color.paper)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { seenGuide = false } label: { Image(systemName: "questionmark.circle") }
                        .accessibilityLabel("איך זה עובד")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { sheet = .about } label: { Image(systemName: "info.circle") }
                        .accessibilityLabel("אודות ומקורות")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Spot.self) { spot in
                if let reading = Library.reading(spot.id), let week = Library.week(on: today) {
                    ReaderView(reading: reading, cycle: week.cycle, aliyah: spot.aliyah)
                }
            }
        }
        .sheet(item: $sheet) { page in
            Group {
                switch page {
                case .list: ReadingsList(current: Library.week(on: today)) { chosen = $0; sheet = nil }
                case .reminder: ReminderSettings()
                case .about: AboutView()
                }
            }
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "he_IL"))
            .tint(.cinnamon)
        }
        .fullScreenCover(isPresented: Binding(get: { !seenGuide }, set: { seenGuide = !$0 })) {
            GuideView { seenGuide = true }
                .environment(\.layoutDirection, .rightToLeft)
                .tint(.cinnamon)
        }
        .task { Reminder.refresh() }
        .onChange(of: phase) { _, p in
            if p == .active { today = Hooks.today; Reminder.refresh() }
        }
    }

    @ViewBuilder
    private func content(_ reading: Reading, _ week: Week) -> some View {
        let all = Library.allVerses(reading)
        let done = store.done(reading, week.cycle, all)
        let next = (0..<7).first { i in
            let v = Library.verses(reading, aliyah: i)
            return store.done(reading, week.cycle, v) < v.count
        }
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "פרשת \(reading.name)")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color.cinnamon)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: chosen == nil ? "שבת \(Library.hebrewDate(week.day)) · לוח ארץ ישראל" : "פרשה שבחרתם")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(.horizontal)

            Shelf(reading: reading, cycle: week.cycle) { path.append(Spot(id: reading.id, aliyah: $0)) }

            VStack(alignment: .leading, spacing: 14) {
                ProgressView(value: Double(done), total: Double(max(all.count, 1)))
                    .tint(.cinnamon)
                    .accessibilityHidden(true)
                Text(verbatim: "\(done) מתוך \(all.count) פסוקים הושלמו")
                    .font(.headline)
                    .foregroundStyle(Color.ink)

                if let next {
                    Button { path.append(Spot(id: reading.id, aliyah: next)) } label: {
                        Text(verbatim: "\(done == 0 ? "להתחיל" : "להמשיך"): עלייה \(Library.ordinalsOfAliyah[next])")
                            .font(.title3.bold())
                            .foregroundStyle(Color.onCinnamon)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("continue")
                } else {
                    HStack(spacing: 12) {
                        Seal(size: 56)
                        Text("הפרשה הושלמה. חזק וברוך!").font(.title3.bold())
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.pistachioSoft, in: RoundedRectangle(cornerRadius: 14))
                }

                Button { sheet = .list } label: { row("כל הפרשות", "books.vertical") }
                Button { sheet = .reminder } label: { row("תזכורת לפי יום", "bell") }
                if chosen != nil {
                    Button { chosen = nil } label: { row("חזרה לפרשת השבוע", "arrow.uturn.backward") }
                }
                Text("מיזם הכלים של גילעד רחמים")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            .padding(.horizontal)
        }
        .padding(.vertical)
    }

    private func row(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color.pistachioSoft, in: RoundedRectangle(cornerRadius: 12))
    }
}

/// שבע עליות כשדרות ספרים על מדף
struct Shelf: View {
    @EnvironmentObject var store: Store
    let reading: Reading
    let cycle: Int
    let open: (Int) -> Void
    @ScaledMetric private var width: CGFloat = 50
    private let heights: [CGFloat] = [190, 176, 198, 182, 194, 172, 186]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(0..<7, id: \.self) { spine($0) }
                }
                .padding(.horizontal)
            }
            Rectangle().fill(Color.cinnamon).frame(height: 10).accessibilityHidden(true)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func spine(_ i: Int) -> some View {
        let verses = Library.verses(reading, aliyah: i)
        let done = store.done(reading, cycle, verses)
        let ratio = verses.isEmpty ? 0 : CGFloat(done) / CGFloat(verses.count)
        let full = !verses.isEmpty && done == verses.count
        let height = heights[i]
        return Button { open(i) } label: {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 8).fill(Color.pistachioSoft)
                Rectangle().fill(Color.pistachio).frame(height: height * ratio)
                VStack(spacing: 6) {
                    Text(Library.ordinals[i])
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer()
                    if full {
                        Seal(size: 38)
                    } else {
                        Text(verbatim: "\(done)/\(verses.count)").font(.caption).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .foregroundStyle(Color.ink)
                .padding(.vertical, 12)
                .padding(.horizontal, 3)
            }
            .frame(width: min(width, 104), height: height)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.cinnamon, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("עלייה \(Library.ordinalsOfAliyah[i]), \(done) מתוך \(verses.count) פסוקים\(full ? ", נחתמה" : "")")
        .accessibilityIdentifier("spine-\(i)")
    }
}

/// חותמת של עלייה שהושלמה
struct Seal: View {
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(Color.cinnamon, lineWidth: size * 0.07)
            Circle().stroke(Color.cinnamon, style: StrokeStyle(lineWidth: size * 0.03, dash: [3, 3])).padding(size * 0.12)
            Image(systemName: "checkmark").font(.system(size: size * 0.42, weight: .heavy)).foregroundStyle(Color.cinnamon)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(-12))
        .accessibilityHidden(true)
    }
}
