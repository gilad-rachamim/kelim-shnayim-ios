import SwiftUI

struct ReaderView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let reading: Reading
    let cycle: Int
    @State var aliyah: Int
    @State private var index = 0
    @State private var sealed = false
    @State private var advancing = false
    @AppStorage("teamim") private var teamim = true
    @AppStorage("textSize") private var textSize = 0
    @AppStorage("wholeAliyah") private var whole = false
    @ScaledMetric(relativeTo: .title) private var base: CGFloat = 27

    private var verses: [VerseRef] { Library.verses(reading, aliyah: aliyah) }
    private var size: CGFloat { base + CGFloat(textSize) * 4 }
    private var ref: VerseRef { verses[min(index, verses.count - 1)] }
    private var current: Int { store.count(reading, cycle, ref) }
    /// בתצוגת עלייה שלמה: הסבב שכבר הושלם בכל הפסוקים
    private var round: Int { verses.map { store.count(reading, cycle, $0) }.min() ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("תצוגה", selection: $whole) {
                    Text("פסוק פסוק").tag(false)
                    Text("עלייה שלמה").tag(true)
                }
                .pickerStyle(.segmented)
                if whole { wholeText } else { oneVerse }
            }
            .padding()
        }
        .background(Color.paper)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle("עלייה \(Library.ordinalsOfAliyah[aliyah])")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { options }
        }
        .onAppear { jumpToOpen() }
        .sheet(isPresented: $sealed) {
            SealedSheet(aliyah: aliyah, hasNext: aliyah < 6) {
                sealed = false
                aliyah += 1
                jumpToOpen()
            } back: {
                sealed = false
                dismiss()
            }
            .environment(\.layoutDirection, .rightToLeft)
            .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        }
    }

    private var oneVerse: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(Library.title(reading.book, ref)).font(.headline).foregroundStyle(Color.cinnamon)
                Spacer()
                Text(verbatim: "\(index + 1) מתוך \(verses.count)").font(.subheadline).foregroundStyle(Color.inkSoft)
            }
            block("מקרא", Library.mikra(reading.book, ref, teamim: teamim), active: current < 2, id: "mikra")
            block("תרגום אונקלוס", Library.targum(reading.book, ref), active: current == 2, id: "targum")
            HStack(spacing: 10) {
                dot(0, "מקרא")
                dot(1, "מקרא")
                dot(2, "תרגום")
            }
        }
    }

    private var wholeText: some View {
        let targum = round == 2
        return VStack(alignment: .leading, spacing: 12) {
            Text(round >= 3 ? "העלייה הושלמה" : targum ? "עכשיו התרגום" : "מקרא, קריאה \(round == 0 ? "ראשונה" : "שנייה")")
                .font(.headline)
                .foregroundStyle(Color.cinnamon)
            ForEach(verses, id: \.self) { v in
                (Text("\(Text_.numeral(v.verse))  ").font(.footnote.bold()).foregroundColor(.cinnamon)
                    + Text(targum ? Library.targum(reading.book, v) : Library.mikra(reading.book, v, teamim: teamim))
                        .font(.system(size: size)))
                    .lineSpacing(10)
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func block(_ title: String, _ text: String, active: Bool, id: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.bold()).foregroundStyle(Color.inkSoft)
            Text(text)
                .font(.system(size: size))
                .lineSpacing(10)
                .foregroundStyle(active ? Color.ink : Color.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(id)
        }
        .padding()
        .background(active ? Color.pistachioSoft : Color.clear, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(active ? Color.cinnamon : Color.pistachio, lineWidth: active ? 2 : 1))
    }

    private func dot(_ i: Int, _ title: String) -> some View {
        let on = current > i
        return Button {
            // נגיעה בנקודה מתקנת: מבטלת אותה ואת שאחריה, או מסמנת עד אליה
            store.set(on ? i : i + 1, reading, cycle, [ref])
        } label: {
            VStack(spacing: 4) {
                Image(systemName: on ? "circle.fill" : "circle").font(.title2).foregroundStyle(Color.cinnamon)
                Text(title).font(.caption).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) \(i == 1 ? "פעם שנייה" : i == 0 ? "פעם ראשונה" : ""), \(on ? "סומן" : "לא סומן")")
        .accessibilityIdentifier("dot-\(i)-\(on ? "on" : "off")")
    }

    private var tapTitle: String {
        let n = whole ? round : current
        switch n {
        case 0: return "קראתי מקרא, פעם ראשונה"
        case 1: return "קראתי מקרא, פעם שנייה"
        case 2: return "קראתי תרגום"
        default: return whole || nextOpen() == nil ? "סיום העלייה" : "לפסוק הבא"
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            if !whole {
                arrow("chevron.backward", "הפסוק הקודם", disabled: index == 0) { index -= 1 }
            }
            Button(action: tap) {
                Text(tapTitle)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.onCinnamon)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("tap")
            if !whole {
                arrow("chevron.forward", "הפסוק הבא", disabled: index >= verses.count - 1) { index += 1 }
            }
        }
        .padding()
        .background(.bar)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func arrow(_ icon: String, _ label: String, disabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.title3.bold()).frame(width: 30, height: 44)
        }
        .buttonStyle(.bordered)
        .disabled(disabled)
        .accessibilityLabel(label)
    }

    private var options: some View {
        Menu {
            Toggle("טעמי המקרא", isOn: $teamim)
            Button("אותיות גדולות יותר", systemImage: "textformat.size.larger") { textSize = min(textSize + 1, 5) }
            Button("אותיות קטנות יותר", systemImage: "textformat.size.smaller") { textSize = max(textSize - 1, -2) }
            Button("איפוס הסימון בעלייה הזו", systemImage: "arrow.counterclockwise", role: .destructive) {
                store.set(0, reading, cycle, verses)
                index = 0
            }
        } label: {
            Image(systemName: "textformat")
        }
        .accessibilityLabel("אפשרויות תצוגה")
    }

    private func nextOpen() -> Int? {
        let order = Array(index + 1 ..< max(index + 1, verses.count)) + Array(0 ..< min(index, verses.count))
        return order.first { store.count(reading, cycle, verses[$0]) < 3 }
    }

    private func jumpToOpen() {
        index = verses.firstIndex { store.count(reading, cycle, $0) < 3 } ?? 0
    }

    private func finishAliyah() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        sealed = true
    }

    private func tap() {
        if advancing { return }
        if whole {
            if round >= 3 { finishAliyah(); return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            let next = round + 1
            store.set(next, reading, cycle, verses.filter { store.count(reading, cycle, $0) < next })
            if next == 3 { finishAliyah() }
            return
        }
        if current >= 3 {
            if let n = nextOpen() { index = n } else { finishAliyah() }
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        store.set(current + 1, reading, cycle, [ref])
        guard current >= 3 else { return }
        // רגע לראות את שלוש הנקודות מלאות ואז ממשיכים
        advancing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            advancing = false
            if let n = nextOpen() { index = n } else { finishAliyah() }
        }
    }
}

struct SealedSheet: View {
    let aliyah: Int
    let hasNext: Bool
    let next: () -> Void
    let back: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Seal(size: 110).padding(.top, 30)
                Text(verbatim: "עלייה \(Library.ordinalsOfAliyah[aliyah]) נחתמה")
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if hasNext {
                    Button(action: next) {
                        Text("לעלייה הבאה").font(.headline).foregroundStyle(Color.onCinnamon).frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button(action: back) { Text("חזרה למדף").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                    .buttonStyle(.bordered)
            }
            .padding()
        }
        .tint(.cinnamon)
    }
}
