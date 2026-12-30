import SwiftUI

struct TimersView: View {
    @EnvironmentObject private var store: ClockStore
    @State private var showCustom = false

    private var theme: NTheme { store.theme }
    private let presets: [(String, Double)] = [
        ("1 мин", 60), ("3 мин", 180), ("5 мин", 300), ("10 мин", 600),
        ("15 мин", 900), ("20 мин", 1200), ("30 мин", 1800), ("1 час", 3600),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if store.notificationsAllowed == false {
                    NotificationWarning(theme: theme) { store.requestNotifications() }
                }

                if !store.timers.isEmpty {
                    SectionLabel(text: "Активные · \(store.timers.count)", theme: theme)
                    TimelineView(.periodic(from: .now, by: 0.25)) { context in
                        VStack(spacing: 12) {
                            ForEach(store.timers) { timer in
                                TimerCard(timer: timer, now: context.date)
                            }
                        }
                    }
                }

                SectionLabel(text: "Быстрый старт", theme: theme)
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                    spacing: 10
                ) {
                    ForEach(presets, id: \.0) { preset in
                        Button {
                            haptic()
                            store.addTimer(label: "", seconds: preset.1)
                        } label: {
                            VStack(spacing: 4) {
                                Text(preset.1 >= 3600 ? "1:00" : Fmt.countdown(preset.1))
                                    .font(.system(size: 19, weight: .bold, design: .monospaced))
                                    .foregroundStyle(theme.text)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(preset.0.uppercased())
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .tracking(1)
                                    .foregroundStyle(theme.muted)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 20).fill(theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.line, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }

                PillButton(title: "Свой таймер", icon: "plus", filled: true, theme: theme) {
                    showCustom = true
                }

                Text("Таймеров может быть несколько сразу. Когда время выйдет — придёт уведомление, даже если приложение закрыто.")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.muted)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .sheet(isPresented: $showCustom) {
            CustomTimerSheet()
                .environmentObject(store)
                .presentationDetents([.medium, .large])
        }
        .onAppear { store.refreshFinishedTimers() }
    }
}

struct NotificationWarning: View {
    let theme: NTheme
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.slash.fill")
                .foregroundStyle(theme.red)
            VStack(alignment: .leading, spacing: 2) {
                Text("Уведомления выключены")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.text)
                Text("Без них будильник и таймер не прозвенят в фоне")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.muted)
            }
            Spacer()
            Button("ВКЛ") { action() }
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(theme.onRed)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(theme.red))
                .buttonStyle(.plain)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.red.opacity(0.5), lineWidth: 1))
    }
}

struct TimerCard: View {
    @EnvironmentObject private var store: ClockStore
    let timer: ClockTimer
    let now: Date

    private var theme: NTheme { store.theme }

    var body: some View {
        let remaining = timer.remaining(now: now)
        HStack(spacing: 16) {
            ZStack {
                DotRing(
                    progress: timer.progress(now: now),
                    dots: 48,
                    color: timer.finished ? theme.red : theme.text,
                    dimColor: theme.faint.opacity(0.55),
                    red: theme.red
                )
                .frame(width: 92, height: 92)
                Image(systemName: timer.finished ? "bell.fill" : (timer.isPaused ? "pause.fill" : "timer"))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(timer.finished ? theme.red : theme.muted)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if timer.isRunning {
                        Circle().fill(theme.red).frame(width: 6, height: 6)
                    }
                    Text(timer.displayLabel.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
                FitDotText(
                    text: Fmt.countdown(remaining),
                    maxWidth: 118,
                    color: timer.finished ? theme.red : theme.text,
                    dimColor: theme.faint.opacity(0.30)
                )
                Text(statusText(remaining: remaining))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.muted)
            }

            Spacer()

            VStack(spacing: 8) {
                if timer.finished {
                    CircleIconButton(icon: "arrow.counterclockwise", size: 42, filled: true, theme: theme) {
                        store.restartTimer(id: timer.id)
                    }
                } else if timer.isRunning {
                    CircleIconButton(icon: "pause.fill", size: 42, filled: true, theme: theme) {
                        store.pauseTimer(id: timer.id)
                    }
                } else {
                    CircleIconButton(icon: "play.fill", size: 42, filled: true, red: true, theme: theme) {
                        store.resumeTimer(id: timer.id)
                    }
                }
                HStack(spacing: 8) {
                    CircleIconButton(icon: "plus", size: 34, theme: theme) {
                        store.addMinute(toTimer: timer.id)
                    }
                    CircleIconButton(icon: "xmark", size: 34, theme: theme) {
                        store.cancelTimer(id: timer.id)
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 24).fill(theme.surface))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(timer.finished ? theme.red.opacity(0.6) : theme.line, lineWidth: 1)
        )
    }

    private func statusText(remaining: Double) -> String {
        if timer.finished { return "ГОТОВО · \(Fmt.durationLabel(timer.totalSeconds))" }
        if timer.isPaused { return "ПАУЗА · \(Fmt.durationLabel(timer.totalSeconds))" }
        if let end = timer.endDate {
            let (time, suffix) = Fmt.clock(date: end, timeZone: .current, use24h: store.use24h)
            return "КОНЕЦ В \(time)\(suffix.map { " " + $0 } ?? "")"
        }
        return Fmt.durationLabel(timer.totalSeconds)
    }
}

struct CustomTimerSheet: View {
    @EnvironmentObject private var store: ClockStore
    @Environment(\.dismiss) private var dismiss
    @State private var hours = 0
    @State private var minutes = 5
    @State private var seconds = 0
    @State private var label = ""

    private var theme: NTheme { store.theme }
    private var total: Double { Double(hours * 3600 + minutes * 60 + seconds) }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 20) {
                HStack {
                    Text("НОВЫЙ ТАЙМЕР")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(theme.text)
                    Spacer()
                    CircleIconButton(icon: "xmark", size: 34, theme: theme) { dismiss() }
                }

                FitDotText(
                    text: Fmt.countdown(total),
                    maxWidth: 280,
                    color: total > 0 ? theme.text : theme.faint,
                    dimColor: theme.faint.opacity(0.30)
                )
                .padding(.vertical, 6)

                HStack(spacing: 0) {
                    wheel(title: "ЧАСЫ", selection: $hours, range: 0..<24)
                    wheel(title: "МИНУТЫ", selection: $minutes, range: 0..<60)
                    wheel(title: "СЕКУНДЫ", selection: $seconds, range: 0..<60)
                }
                .frame(height: 170)

                TextField("Название, например «Чай»", text: $label)
                    .font(.system(size: 16))
                    .foregroundStyle(theme.text)
                    .padding(.horizontal, 16)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 16).fill(theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.line, lineWidth: 1))

                PillButton(title: "Запустить", icon: "play.fill", filled: true, red: true, theme: theme) {
                    guard total > 0 else { return }
                    store.addTimer(
                        label: label.trimmingCharacters(in: .whitespaces),
                        seconds: total
                    )
                    dismiss()
                }
                .opacity(total > 0 ? 1 : 0.35)
                .disabled(total == 0)

                Spacer()
            }
            .padding(20)
        }
        .preferredColorScheme(store.dark ? .dark : .light)
    }

    private func wheel(title: String, selection: Binding<Int>, range: Range<Int>) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(theme.muted)
            Picker(title, selection: selection) {
                ForEach(Array(range), id: \.self) { value in
                    Text(Fmt.pad(value))
                        .font(.system(size: 22, weight: .semibold, design: .monospaced))
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .clipped()
        }
        .frame(maxWidth: .infinity)
    }
}
