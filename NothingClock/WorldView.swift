import SwiftUI

struct WorldView: View {
    @EnvironmentObject private var store: ClockStore
    @State private var showAdd = false

    private var theme: NTheme { store.theme }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    localHero

                    HStack {
                        SectionLabel(text: "Города · \(store.cities.count)", theme: theme)
                        Text("КРЕСТИК — УДАЛИТЬ")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundStyle(theme.faint)
                    }

                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 10) {
                            ForEach(store.cities) { city in
                                cityRow(city, now: context.date)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 18)
            }

            PillButton(title: "Добавить город", icon: "plus", filled: true, theme: theme) {
                showAdd = true
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .sheet(isPresented: $showAdd) {
            CityPicker()
                .environmentObject(store)
                .presentationDetents([.large])
        }
    }

    private var localHero: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let (time, suffix) = Fmt.clock(
                date: now, timeZone: .current, use24h: store.use24h, seconds: true
            )
            HStack(spacing: 18) {
                AnalogDotClock(date: now, timeZone: .current, theme: theme)
                    .frame(width: 112, height: 112)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Circle().fill(theme.red).frame(width: 6, height: 6)
                        Text("СЕЙЧАС У ТЕБЯ")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(2)
                            .foregroundStyle(theme.muted)
                    }
                    HStack(alignment: .bottom, spacing: 7) {
                        FitDotText(
                            text: time, maxWidth: 168,
                            color: theme.text, dimColor: theme.faint.opacity(0.30)
                        )
                        if let suffix {
                            Text(suffix)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(theme.red)
                                .padding(.bottom, 2)
                        }
                    }
                    Text(Self.fullDate(now))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 26).fill(theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(theme.line, lineWidth: 1))
        }
    }

    private static func fullDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EEEE, d MMMM"
        let s = f.string(from: date)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func cityRow(_ city: City, now: Date) -> some View {
        let (time, suffix) = Fmt.clock(date: now, timeZone: city.timeZone, use24h: store.use24h)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = city.timeZone
        let hour = cal.component(.hour, from: now)
        let isDay = hour >= 6 && hour < 22

        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(city.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                    Image(systemName: isDay ? "sun.max.fill" : "moon.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(isDay ? theme.red : theme.muted)
                }
                Text(offsetText(city, now: now))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.muted)
            }
            Spacer()
            HStack(alignment: .bottom, spacing: 6) {
                DotText(
                    text: time, dot: 3.3,
                    color: theme.text, dimColor: theme.faint.opacity(0.25)
                )
                if let suffix {
                    Text(suffix)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.red)
                        .padding(.bottom, 1)
                }
            }
            CircleIconButton(icon: "xmark", size: 30, theme: theme) {
                store.removeCity(city)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .background(RoundedRectangle(cornerRadius: 22).fill(theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.line, lineWidth: 1))
    }

    private func offsetText(_ city: City, now: Date) -> String {
        let localOffset = TimeZone.current.secondsFromGMT(for: now)
        let cityOffset = city.timeZone.secondsFromGMT(for: now)
        let diffHours = Double(cityOffset - localOffset) / 3600

        var localCal = Calendar(identifier: .gregorian)
        localCal.timeZone = .current
        var cityCal = Calendar(identifier: .gregorian)
        cityCal.timeZone = city.timeZone
        let localDay = localCal.component(.day, from: now)
        let cityDay = cityCal.component(.day, from: now)
        let dayText: String
        if cityDay == localDay {
            dayText = "Сегодня"
        } else if cityOffset > localOffset {
            dayText = "Завтра"
        } else {
            dayText = "Вчера"
        }

        if diffHours == 0 { return "\(dayText) · то же время" }
        let sign = diffHours > 0 ? "+" : "−"
        let absHours = abs(diffHours)
        let hoursText = absHours == floor(absHours)
            ? "\(Int(absHours))"
            : String(format: "%.1f", absHours).replacingOccurrences(of: ".", with: ",")
        return "\(dayText) · \(sign)\(hoursText) ч"
    }
}

// MARK: - Analog dot clock

struct AnalogDotClock: View {
    let date: Date
    let timeZone: TimeZone
    let theme: NTheme

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 4

            // 60 minute dots, every 5th brighter/bigger
            for i in 0..<60 {
                let angle = Double(i) / 60 * 2 * Double.pi - Double.pi / 2
                let x = center.x + CGFloat(cos(angle)) * radius
                let y = center.y + CGFloat(sin(angle)) * radius
                let major = i % 5 == 0
                let d: CGFloat = major ? 5 : 2.5
                let rect = CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)
                ctx.fill(
                    Path(ellipseIn: rect),
                    with: .color(major ? theme.text : theme.faint)
                )
            }

            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = timeZone
            let h = Double(cal.component(.hour, from: date) % 12)
            let m = Double(cal.component(.minute, from: date))
            let s = Double(cal.component(.second, from: date))

            func hand(fraction: Double, length: CGFloat, width: CGFloat, color: Color) {
                let angle = fraction * 2 * Double.pi - Double.pi / 2
                var path = Path()
                path.move(to: center)
                path.addLine(to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * length,
                    y: center.y + CGFloat(sin(angle)) * length
                ))
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }

            hand(fraction: (h + m / 60) / 12, length: radius * 0.52, width: 5, color: theme.text)
            hand(fraction: (m + s / 60) / 60, length: radius * 0.78, width: 3.5, color: theme.text)
            hand(fraction: s / 60, length: radius * 0.86, width: 1.6, color: theme.red)

            let dotRect = CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)
            ctx.fill(Path(ellipseIn: dotRect), with: .color(theme.red))
        }
    }
}

// MARK: - City picker

struct CityPicker: View {
    @EnvironmentObject private var store: ClockStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var theme: NTheme { store.theme }

    private var filtered: [City] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return CityCatalog.all }
        return CityCatalog.all.filter {
            $0.name.lowercased().contains(q) || $0.country.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    Text("ДОБАВИТЬ ГОРОД")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(theme.text)
                    Spacer()
                    CircleIconButton(icon: "xmark", size: 34, theme: theme) { dismiss() }
                }

                HStack(spacing: 9) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(theme.muted)
                    TextField("Поиск города или страны", text: $query)
                        .font(.system(size: 16))
                        .foregroundStyle(theme.text)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 16).fill(theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.line, lineWidth: 1))

                TimelineView(.periodic(from: .now, by: 30)) { context in
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(filtered) { city in
                                cityOption(city, now: context.date)
                            }
                            if filtered.isEmpty {
                                Text("Ничего не нашлось")
                                    .font(.system(size: 14))
                                    .foregroundStyle(theme.muted)
                                    .padding(.top, 30)
                            }
                        }
                        .padding(.bottom, 20)
                    }
                }
            }
            .padding(20)
        }
        .preferredColorScheme(store.dark ? .dark : .light)
    }

    private func cityOption(_ city: City, now: Date) -> some View {
        let added = store.cities.contains(city)
        let (time, suffix) = Fmt.clock(date: now, timeZone: city.timeZone, use24h: store.use24h)
        return Button {
            if added {
                store.removeCity(city)
            } else {
                store.addCity(city)
                hapticSuccess()
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(city.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.text)
                    Text(city.country)
                        .font(.system(size: 12))
                        .foregroundStyle(theme.muted)
                }
                Spacer()
                Text(time + (suffix.map { " " + $0 } ?? ""))
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.muted)
                ZStack {
                    Circle()
                        .fill(added ? theme.red : theme.surface2)
                        .frame(width: 32, height: 32)
                    Image(systemName: added ? "checkmark" : "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(added ? .white : theme.text)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 18).fill(theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
