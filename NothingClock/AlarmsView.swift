import SwiftUI

struct AlarmsView: View {
    @EnvironmentObject private var store: ClockStore
    @State private var editing: Alarm? = nil
    @State private var showNew = false

    private var theme: NTheme { store.theme }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.notificationsAllowed == false {
                        NotificationWarning(theme: theme) { store.requestNotifications() }
                    }

                    if let next = store.nextAlarm {
                        nextBanner(alarm: next.alarm, fire: next.fire)
                    }

                    SectionLabel(text: "Будильники · \(store.alarms.count)", theme: theme)

                    if store.alarms.isEmpty {
                        VStack(spacing: 10) {
                            DotText(text: "07:00", dot: 6, color: theme.faint)
                                .padding(.top, 26)
                            Text("БУДИЛЬНИКОВ ПОКА НЕТ")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .tracking(2)
                                .foregroundStyle(theme.faint)
                            Text("Нажми «+», чтобы добавить первый")
                                .font(.system(size: 13))
                                .foregroundStyle(theme.muted)
                                .padding(.bottom, 20)
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        ForEach(store.alarms) { alarm in
                            alarmRow(alarm)
                        }
                    }

                    Text("Будильник звонит уведомлением со звуком. Разреши уведомления и не выключай звук полностью — iOS не даёт сторонним приложениям пробивать беззвучный режим, как системные часы.")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 18)
            }

            PillButton(title: "Новый будильник", icon: "plus", filled: true, theme: theme) {
                showNew = true
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .sheet(isPresented: $showNew) {
            AlarmEditor(alarm: Alarm(), isNew: true)
                .environmentObject(store)
                .presentationDetents([.large])
        }
        .sheet(item: $editing) { alarm in
            AlarmEditor(alarm: alarm, isNew: false)
                .environmentObject(store)
                .presentationDetents([.large])
        }
    }

    private func nextBanner(alarm: Alarm, fire: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(theme.red).frame(width: 46, height: 46)
                    Image(systemName: "alarm.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("СЛЕДУЮЩИЙ · \(Fmt.untilText(fire, now: context.date).uppercased())")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(theme.red)
                    Text("\(alarm.displayLabel) · \(timeString(alarm))")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 22).fill(theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.red.opacity(0.45), lineWidth: 1))
        }
    }

    private func timeString(_ alarm: Alarm) -> String {
        let (time, suffix) = Fmt.clock(hour: alarm.hour, minute: alarm.minute, use24h: store.use24h)
        return time + (suffix.map { " " + $0 } ?? "")
    }

    private func alarmRow(_ alarm: Alarm) -> some View {
        let (time, suffix) = Fmt.clock(hour: alarm.hour, minute: alarm.minute, use24h: store.use24h)
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .bottom, spacing: 7) {
                    DotText(
                        text: time, dot: 5.2,
                        color: alarm.enabled ? theme.text : theme.faint,
                        dimColor: theme.faint.opacity(0.25)
                    )
                    if let suffix {
                        Text(suffix)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(alarm.enabled ? theme.red : theme.faint)
                            .padding(.bottom, 2)
                    }
                }
                HStack(spacing: 6) {
                    if alarm.enabled { Circle().fill(theme.red).frame(width: 6, height: 6) }
                    Text("\(alarm.displayLabel) · \(alarm.repeatText)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(alarm.enabled ? theme.muted : theme.faint)
                        .lineLimit(1)
                }
            }
            Spacer()
            NToggle(
                isOn: Binding(
                    get: { alarm.enabled },
                    set: { store.setAlarmEnabled(id: alarm.id, enabled: $0) }
                ),
                theme: theme
            )
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 24).fill(theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(theme.line, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            haptic(.light)
            editing = alarm
        }
        .contextMenu {
            Button(role: .destructive) {
                store.deleteAlarm(id: alarm.id)
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }
}

// MARK: - Editor

struct AlarmEditor: View {
    @EnvironmentObject private var store: ClockStore
    @Environment(\.dismiss) private var dismiss

    let isNew: Bool
    @State private var draft: Alarm
    @State private var time: Date

    init(alarm: Alarm, isNew: Bool) {
        self.isNew = isNew
        _draft = State(initialValue: alarm)
        var comps = DateComponents()
        comps.hour = alarm.hour
        comps.minute = alarm.minute
        _time = State(initialValue: Calendar.current.date(from: comps) ?? Date())
    }

    private var theme: NTheme { store.theme }
    private let dayOrder: [(Int, String)] = [
        (2, "Пн"), (3, "Вт"), (4, "Ср"), (5, "Чт"), (6, "Пт"), (7, "Сб"), (1, "Вс"),
    ]

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text(isNew ? "НОВЫЙ БУДИЛЬНИК" : "БУДИЛЬНИК")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .tracking(2)
                            .foregroundStyle(theme.text)
                        Spacer()
                        CircleIconButton(icon: "xmark", size: 34, theme: theme) { dismiss() }
                    }

                    DatePicker(
                        "Время", selection: $time,
                        displayedComponents: [.hourAndMinute]
                    )
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 24).fill(theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(theme.line, lineWidth: 1))
                    .onChange(of: time) { _, newValue in
                        draft.hour = Calendar.current.component(.hour, from: newValue)
                        draft.minute = Calendar.current.component(.minute, from: newValue)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Повтор", theme: theme)
                        HStack(spacing: 8) {
                            ForEach(dayOrder, id: \.0) { day, name in
                                let selected = draft.weekdays.contains(day)
                                Button {
                                    haptic(.light)
                                    if selected {
                                        draft.weekdays.removeAll { $0 == day }
                                    } else {
                                        draft.weekdays.append(day)
                                    }
                                } label: {
                                    Text(name.uppercased())
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundStyle(selected ? .white : theme.muted)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(
                                            Circle().fill(selected ? theme.red : theme.surface2)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        HStack(spacing: 8) {
                            presetChip("Один раз", days: [])
                            presetChip("Будни", days: [2, 3, 4, 5, 6])
                            presetChip("Выходные", days: [7, 1])
                            presetChip("Каждый день", days: [1, 2, 3, 4, 5, 6, 7])
                        }
                        Text(draft.repeatText)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(theme.muted)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Название", theme: theme)
                        TextField("Например «Подъём»", text: $draft.label)
                            .font(.system(size: 16))
                            .foregroundStyle(theme.text)
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                            .background(RoundedRectangle(cornerRadius: 16).fill(theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.line, lineWidth: 1))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Отложить на", theme: theme)
                        HStack(spacing: 8) {
                            ForEach([5, 9, 15, 30], id: \.self) { minutes in
                                let selected = draft.snoozeMinutes == minutes
                                Button {
                                    haptic(.light)
                                    draft.snoozeMinutes = minutes
                                } label: {
                                    Text("\(minutes) МИН")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundStyle(selected ? theme.bg : theme.muted)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 42)
                                        .background(Capsule().fill(selected ? theme.text : theme.surface2))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack {
                        Text("Включён")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(theme.text)
                        Spacer()
                        NToggle(isOn: $draft.enabled, theme: theme)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 56)
                    .background(RoundedRectangle(cornerRadius: 16).fill(theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.line, lineWidth: 1))

                    if let fire = draft.nextFire() {
                        Text("Прозвенит \(Fmt.untilText(fire))")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.red)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    PillButton(title: "Сохранить", icon: "checkmark", filled: true, red: true, theme: theme) {
                        var alarm = draft
                        alarm.hour = Calendar.current.component(.hour, from: time)
                        alarm.minute = Calendar.current.component(.minute, from: time)
                        alarm.label = alarm.label.trimmingCharacters(in: .whitespaces)
                        store.upsert(alarm: alarm)
                        hapticSuccess()
                        dismiss()
                    }

                    if !isNew {
                        PillButton(title: "Удалить будильник", icon: "trash", theme: theme) {
                            store.deleteAlarm(id: draft.id)
                            dismiss()
                        }
                    }
                }
                .padding(20)
            }
        }
        .preferredColorScheme(store.dark ? .dark : .light)
    }

    private func presetChip(_ title: String, days: [Int]) -> some View {
        let selected = Set(draft.weekdays) == Set(days)
        return Button {
            haptic(.light)
            draft.weekdays = days
        } label: {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(selected ? theme.bg : theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(Capsule().fill(selected ? theme.text : theme.surface2))
        }
        .buttonStyle(.plain)
    }
}
