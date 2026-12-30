import Foundation
import SwiftUI
import UserNotifications

// MARK: - Models

struct Alarm: Identifiable, Codable, Equatable {
    var id = UUID()
    var hour: Int = 7
    var minute: Int = 0
    var label: String = ""
    var weekdays: [Int] = [] // Calendar weekday: 1 = Sunday ... 7 = Saturday; empty = once
    var enabled: Bool = true
    var snoozeMinutes: Int = 9

    var displayLabel: String { label.isEmpty ? "Будильник" : label }

    var repeatText: String {
        if weekdays.isEmpty { return "Один раз" }
        let set = Set(weekdays)
        if set == Set([2, 3, 4, 5, 6]) { return "Будни" }
        if set == Set([1, 7]) { return "Выходные" }
        if set.count == 7 { return "Каждый день" }
        let names: [Int: String] = [2: "Пн", 3: "Вт", 4: "Ср", 5: "Чт", 6: "Пт", 7: "Сб", 1: "Вс"]
        return [2, 3, 4, 5, 6, 7, 1].filter { set.contains($0) }.compactMap { names[$0] }.joined(separator: " ")
    }

    /// Next fire date strictly after `now`.
    func nextFire(after now: Date = Date()) -> Date? {
        guard enabled else { return nil }
        let cal = Calendar.current
        for dayOffset in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            guard let fire = cal.date(from: comps), fire > now else { continue }
            if weekdays.isEmpty { return fire }
            if weekdays.contains(cal.component(.weekday, from: fire)) { return fire }
        }
        return nil
    }
}

struct ClockTimer: Identifiable, Codable, Equatable {
    var id = UUID()
    var label: String = ""
    var totalSeconds: Double = 300
    var endDate: Date? = nil          // set while running
    var remainingWhenPaused: Double? = nil
    var finished: Bool = false

    var displayLabel: String { label.isEmpty ? "Таймер" : label }
    var isRunning: Bool { endDate != nil && !finished }
    var isPaused: Bool { remainingWhenPaused != nil && !finished }

    func remaining(now: Date = Date()) -> Double {
        if finished { return 0 }
        if let end = endDate { return max(0, end.timeIntervalSince(now)) }
        if let paused = remainingWhenPaused { return paused }
        return totalSeconds
    }

    func progress(now: Date = Date()) -> Double {
        guard totalSeconds > 0 else { return 0 }
        return (1 - remaining(now: now) / totalSeconds).clamped01
    }
}

struct Lap: Identifiable, Codable, Equatable {
    var id = UUID()
    var total: Double // stopwatch total at lap moment
}

struct City: Identifiable, Codable, Equatable, Hashable {
    var name: String
    var country: String
    var timeZoneID: String
    var id: String { timeZoneID + "|" + name }
    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }
}

enum CityCatalog {
    static let all: [City] = [
        City(name: "Москва", country: "Россия", timeZoneID: "Europe/Moscow"),
        City(name: "Санкт-Петербург", country: "Россия", timeZoneID: "Europe/Moscow"),
        City(name: "Калининград", country: "Россия", timeZoneID: "Europe/Kaliningrad"),
        City(name: "Самара", country: "Россия", timeZoneID: "Europe/Samara"),
        City(name: "Екатеринбург", country: "Россия", timeZoneID: "Asia/Yekaterinburg"),
        City(name: "Омск", country: "Россия", timeZoneID: "Asia/Omsk"),
        City(name: "Новосибирск", country: "Россия", timeZoneID: "Asia/Novosibirsk"),
        City(name: "Красноярск", country: "Россия", timeZoneID: "Asia/Krasnoyarsk"),
        City(name: "Иркутск", country: "Россия", timeZoneID: "Asia/Irkutsk"),
        City(name: "Якутск", country: "Россия", timeZoneID: "Asia/Yakutsk"),
        City(name: "Владивосток", country: "Россия", timeZoneID: "Asia/Vladivostok"),
        City(name: "Минск", country: "Беларусь", timeZoneID: "Europe/Minsk"),
        City(name: "Киев", country: "Украина", timeZoneID: "Europe/Kyiv"),
        City(name: "Алматы", country: "Казахстан", timeZoneID: "Asia/Almaty"),
        City(name: "Ташкент", country: "Узбекистан", timeZoneID: "Asia/Tashkent"),
        City(name: "Тбилиси", country: "Грузия", timeZoneID: "Asia/Tbilisi"),
        City(name: "Ереван", country: "Армения", timeZoneID: "Asia/Yerevan"),
        City(name: "Баку", country: "Азербайджан", timeZoneID: "Asia/Baku"),
        City(name: "Лондон", country: "Великобритания", timeZoneID: "Europe/London"),
        City(name: "Париж", country: "Франция", timeZoneID: "Europe/Paris"),
        City(name: "Берлин", country: "Германия", timeZoneID: "Europe/Berlin"),
        City(name: "Мадрид", country: "Испания", timeZoneID: "Europe/Madrid"),
        City(name: "Рим", country: "Италия", timeZoneID: "Europe/Rome"),
        City(name: "Амстердам", country: "Нидерланды", timeZoneID: "Europe/Amsterdam"),
        City(name: "Варшава", country: "Польша", timeZoneID: "Europe/Warsaw"),
        City(name: "Прага", country: "Чехия", timeZoneID: "Europe/Prague"),
        City(name: "Вена", country: "Австрия", timeZoneID: "Europe/Vienna"),
        City(name: "Стокгольм", country: "Швеция", timeZoneID: "Europe/Stockholm"),
        City(name: "Хельсинки", country: "Финляндия", timeZoneID: "Europe/Helsinki"),
        City(name: "Стамбул", country: "Турция", timeZoneID: "Europe/Istanbul"),
        City(name: "Дубай", country: "ОАЭ", timeZoneID: "Asia/Dubai"),
        City(name: "Доха", country: "Катар", timeZoneID: "Asia/Qatar"),
        City(name: "Тегеран", country: "Иран", timeZoneID: "Asia/Tehran"),
        City(name: "Мумбаи", country: "Индия", timeZoneID: "Asia/Kolkata"),
        City(name: "Бангкок", country: "Таиланд", timeZoneID: "Asia/Bangkok"),
        City(name: "Сингапур", country: "Сингапур", timeZoneID: "Asia/Singapore"),
        City(name: "Гонконг", country: "Китай", timeZoneID: "Asia/Hong_Kong"),
        City(name: "Пекин", country: "Китай", timeZoneID: "Asia/Shanghai"),
        City(name: "Сеул", country: "Южная Корея", timeZoneID: "Asia/Seoul"),
        City(name: "Токио", country: "Япония", timeZoneID: "Asia/Tokyo"),
        City(name: "Сидней", country: "Австралия", timeZoneID: "Australia/Sydney"),
        City(name: "Окленд", country: "Новая Зеландия", timeZoneID: "Pacific/Auckland"),
        City(name: "Нью-Йорк", country: "США", timeZoneID: "America/New_York"),
        City(name: "Чикаго", country: "США", timeZoneID: "America/Chicago"),
        City(name: "Денвер", country: "США", timeZoneID: "America/Denver"),
        City(name: "Лос-Анджелес", country: "США", timeZoneID: "America/Los_Angeles"),
        City(name: "Торонто", country: "Канада", timeZoneID: "America/Toronto"),
        City(name: "Ванкувер", country: "Канада", timeZoneID: "America/Vancouver"),
        City(name: "Мехико", country: "Мексика", timeZoneID: "America/Mexico_City"),
        City(name: "Сан-Паулу", country: "Бразилия", timeZoneID: "America/Sao_Paulo"),
        City(name: "Буэнос-Айрес", country: "Аргентина", timeZoneID: "America/Argentina/Buenos_Aires"),
        City(name: "Каир", country: "Египет", timeZoneID: "Africa/Cairo"),
        City(name: "Йоханнесбург", country: "ЮАР", timeZoneID: "Africa/Johannesburg"),
        City(name: "Рейкьявик", country: "Исландия", timeZoneID: "Atlantic/Reykjavik"),
        City(name: "Гонолулу", country: "США", timeZoneID: "Pacific/Honolulu"),
        City(name: "Анкоридж", country: "США", timeZoneID: "America/Anchorage"),
    ]

    static let defaults: [City] = [
        City(name: "Москва", country: "Россия", timeZoneID: "Europe/Moscow"),
        City(name: "Лондон", country: "Великобритания", timeZoneID: "Europe/London"),
        City(name: "Дубай", country: "ОАЭ", timeZoneID: "Asia/Dubai"),
        City(name: "Нью-Йорк", country: "США", timeZoneID: "America/New_York"),
        City(name: "Токио", country: "Япония", timeZoneID: "Asia/Tokyo"),
    ]
}

// MARK: - Formatting

enum Fmt {
    static func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

    /// HH:MM or H:MM AM/PM depending on setting. Returns (text, suffix).
    static func clock(hour: Int, minute: Int, use24h: Bool) -> (String, String?) {
        if use24h { return ("\(pad(hour)):\(pad(minute))", nil) }
        let suffix = hour < 12 ? "AM" : "PM"
        var h = hour % 12
        if h == 0 { h = 12 }
        return ("\(h):\(pad(minute))", suffix)
    }

    static func clock(date: Date, timeZone: TimeZone, use24h: Bool, seconds: Bool = false) -> (String, String?) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let h = cal.component(.hour, from: date)
        let m = cal.component(.minute, from: date)
        let s = cal.component(.second, from: date)
        let (base, suffix) = clock(hour: h, minute: m, use24h: use24h)
        return (seconds ? base + ":\(pad(s))" : base, suffix)
    }

    /// Stopwatch: MM:SS.cc or H:MM:SS.cc
    static func stopwatch(_ t: Double) -> String {
        let total = max(0, t)
        let h = Int(total) / 3600
        let m = (Int(total) % 3600) / 60
        let s = Int(total) % 60
        let cs = Int((total - floor(total)) * 100)
        if h > 0 { return "\(h):\(pad(m)):\(pad(s)).\(pad(cs))" }
        return "\(pad(m)):\(pad(s)).\(pad(cs))"
    }

    /// Timer remaining: H:MM:SS or MM:SS (ceil so 0 only at the end)
    static func countdown(_ t: Double) -> String {
        let total = max(0, Int(ceil(t)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return "\(h):\(pad(m)):\(pad(s))" }
        return "\(pad(m)):\(pad(s))"
    }

    static func durationLabel(_ seconds: Double) -> String {
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h) ч") }
        if m > 0 { parts.append("\(m) мин") }
        if s > 0 || parts.isEmpty { parts.append("\(s) сек") }
        return parts.joined(separator: " ")
    }

    static func untilText(_ date: Date, now: Date = Date()) -> String {
        let diff = date.timeIntervalSince(now)
        if diff < 60 { return "меньше минуты" }
        let mins = Int(diff / 60)
        let h = mins / 60
        let m = mins % 60
        if h >= 24 {
            let d = h / 24
            return d == 1 ? "завтра" : "через \(d) дн."
        }
        if h == 0 { return "через \(m) мин" }
        if m == 0 { return "через \(h) ч" }
        return "через \(h) ч \(m) мин"
    }
}

// MARK: - Store

@MainActor
final class ClockStore: ObservableObject {
    @Published var alarms: [Alarm] = []
    @Published var timers: [ClockTimer] = []
    @Published var cities: [City] = CityCatalog.defaults
    @Published var dark: Bool = true
    @Published var use24h: Bool = true
    @Published var keepAwake: Bool = true

    // Stopwatch
    @Published var swAccumulated: Double = 0
    @Published var swStartDate: Date? = nil
    @Published var laps: [Lap] = []

    // Ringing presentation
    @Published var ringingAlarm: Alarm? = nil
    @Published var ringingTimer: ClockTimer? = nil

    @Published var notificationsAllowed: Bool? = nil

    var theme: NTheme { NTheme(dark: dark) }
    var swRunning: Bool { swStartDate != nil }

    private let defaults = UserDefaults.standard

    init() {
        load()
        refreshFinishedTimers()
        Task { await refreshNotificationStatus() }
    }

    // MARK: Persistence

    private struct SavedState: Codable {
        var alarms: [Alarm]
        var timers: [ClockTimer]
        var cities: [City]
        var dark: Bool
        var use24h: Bool
        var keepAwake: Bool
        var swAccumulated: Double
        var swStartDate: Date?
        var laps: [Lap]
    }

    func save() {
        let state = SavedState(
            alarms: alarms, timers: timers, cities: cities,
            dark: dark, use24h: use24h, keepAwake: keepAwake,
            swAccumulated: swAccumulated, swStartDate: swStartDate, laps: laps
        )
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: "nothingClockState.v1")
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: "nothingClockState.v1"),
              let state = try? JSONDecoder().decode(SavedState.self, from: data) else { return }
        alarms = state.alarms
        timers = state.timers
        cities = state.cities
        dark = state.dark
        use24h = state.use24h
        keepAwake = state.keepAwake
        swAccumulated = state.swAccumulated
        swStartDate = state.swStartDate
        laps = state.laps
    }

    // MARK: Notifications

    func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsAllowed = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
    }

    func requestNotifications() {
        Task {
            let granted = (try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            notificationsAllowed = granted
            if granted { rescheduleAll() }
        }
    }

    static func registerCategories() {
        let snooze = UNNotificationAction(identifier: "SNOOZE", title: "Отложить", options: [])
        let stop = UNNotificationAction(identifier: "STOP", title: "Выключить", options: [.destructive])
        let alarmCategory = UNNotificationCategory(
            identifier: "ALARM", actions: [snooze, stop],
            intentIdentifiers: [], options: []
        )
        let timerCategory = UNNotificationCategory(
            identifier: "TIMER", actions: [stop],
            intentIdentifiers: [], options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([alarmCategory, timerCategory])
    }

    func rescheduleAll() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter {
                $0.hasPrefix("alarm-") || $0.hasPrefix("timer-") || $0.hasPrefix("snooze-")
            }
            // Keep snoozes that are already ticking; drop the rest and rebuild.
            let rebuild = ids.filter { !$0.hasPrefix("snooze-") }
            center.removePendingNotificationRequests(withIdentifiers: rebuild)
            Task { @MainActor in
                for alarm in self.alarms where alarm.enabled {
                    self.schedule(alarm: alarm)
                }
                for timer in self.timers where timer.isRunning {
                    self.schedule(timer: timer)
                }
            }
        }
    }

    private func schedule(alarm: Alarm) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = alarm.displayLabel
        let (time, suffix) = Fmt.clock(hour: alarm.hour, minute: alarm.minute, use24h: use24h)
        content.body = "Будильник · \(time)\(suffix.map { " " + $0 } ?? "")"
        content.sound = .default
        content.categoryIdentifier = "ALARM"
        content.userInfo = ["alarmID": alarm.id.uuidString]

        if alarm.weekdays.isEmpty {
            var comps = DateComponents()
            comps.hour = alarm.hour
            comps.minute = alarm.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(
                identifier: "alarm-\(alarm.id.uuidString)-once",
                content: content, trigger: trigger
            )
            center.add(req)
        } else {
            for weekday in alarm.weekdays {
                var comps = DateComponents()
                comps.weekday = weekday
                comps.hour = alarm.hour
                comps.minute = alarm.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                let req = UNNotificationRequest(
                    identifier: "alarm-\(alarm.id.uuidString)-\(weekday)",
                    content: content, trigger: trigger
                )
                center.add(req)
            }
        }
    }

    private func schedule(timer: ClockTimer) {
        guard let end = timer.endDate else { return }
        let interval = end.timeIntervalSinceNow
        guard interval > 0.5 else { return }
        let content = UNMutableNotificationContent()
        content.title = timer.displayLabel
        content.body = "Таймер завершён · \(Fmt.durationLabel(timer.totalSeconds))"
        content.sound = .default
        content.categoryIdentifier = "TIMER"
        content.userInfo = ["timerID": timer.id.uuidString]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let req = UNNotificationRequest(
            identifier: "timer-\(timer.id.uuidString)",
            content: content, trigger: trigger
        )
        UNUserNotificationCenter.current().add(req)
    }

    func snooze(alarm: Alarm) {
        let content = UNMutableNotificationContent()
        content.title = alarm.displayLabel
        content.body = "Отложенный будильник"
        content.sound = .default
        content.categoryIdentifier = "ALARM"
        content.userInfo = ["alarmID": alarm.id.uuidString]
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: Double(alarm.snoozeMinutes) * 60, repeats: false
        )
        let req = UNNotificationRequest(
            identifier: "snooze-\(alarm.id.uuidString)-\(Int(Date().timeIntervalSince1970))",
            content: content, trigger: trigger
        )
        UNUserNotificationCenter.current().add(req)
        ringingAlarm = nil
    }

    // MARK: Alarms CRUD

    func upsert(alarm: Alarm) {
        if let idx = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[idx] = alarm
        } else {
            alarms.append(alarm)
        }
        alarms.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        save()
        if notificationsAllowed != true { requestNotifications() }
        rescheduleAll()
    }

    func deleteAlarm(id: UUID) {
        alarms.removeAll { $0.id == id }
        save()
        rescheduleAll()
    }

    func setAlarmEnabled(id: UUID, enabled: Bool) {
        guard let idx = alarms.firstIndex(where: { $0.id == id }) else { return }
        alarms[idx].enabled = enabled
        save()
        if enabled && notificationsAllowed != true { requestNotifications() }
        rescheduleAll()
    }

    var nextAlarm: (alarm: Alarm, fire: Date)? {
        alarms.compactMap { alarm in alarm.nextFire().map { (alarm, $0) } }
            .min { $0.1 < $1.1 }
    }

    // MARK: Timers CRUD

    func addTimer(label: String, seconds: Double) {
        var timer = ClockTimer(label: label, totalSeconds: seconds)
        timer.endDate = Date().addingTimeInterval(seconds)
        timers.insert(timer, at: 0)
        save()
        if notificationsAllowed != true { requestNotifications() }
        schedule(timer: timer)
    }

    func pauseTimer(id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[idx].remainingWhenPaused = timers[idx].remaining()
        timers[idx].endDate = nil
        save()
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["timer-\(id.uuidString)"])
    }

    func resumeTimer(id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        let remaining = timers[idx].remainingWhenPaused ?? timers[idx].totalSeconds
        timers[idx].remainingWhenPaused = nil
        timers[idx].finished = false
        timers[idx].endDate = Date().addingTimeInterval(remaining)
        save()
        schedule(timer: timers[idx])
    }

    func addMinute(toTimer id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        if timers[idx].finished {
            // "+1 минута" on a finished timer runs one more minute.
            timers[idx].finished = false
            timers[idx].remainingWhenPaused = nil
            timers[idx].endDate = Date().addingTimeInterval(60)
            save()
            schedule(timer: timers[idx])
            return
        }
        timers[idx].totalSeconds += 60
        if let end = timers[idx].endDate {
            timers[idx].endDate = end.addingTimeInterval(60)
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: ["timer-\(id.uuidString)"])
            schedule(timer: timers[idx])
        } else if let paused = timers[idx].remainingWhenPaused {
            timers[idx].remainingWhenPaused = paused + 60
        }
        timers[idx].finished = false
        save()
    }

    func cancelTimer(id: UUID) {
        timers.removeAll { $0.id == id }
        save()
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["timer-\(id.uuidString)"])
    }

    func restartTimer(id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[idx].finished = false
        timers[idx].remainingWhenPaused = nil
        timers[idx].endDate = Date().addingTimeInterval(timers[idx].totalSeconds)
        save()
        schedule(timer: timers[idx])
    }

    /// Mark timers whose end passed while the app was away; ring the first one.
    func refreshFinishedTimers(ring: Bool = false) {
        var changed = false
        for idx in timers.indices where timers[idx].isRunning && timers[idx].remaining() <= 0 {
            timers[idx].finished = true
            timers[idx].endDate = nil
            changed = true
            if ring && ringingTimer == nil {
                ringingTimer = timers[idx]
            }
        }
        if changed { save() }
    }

    // MARK: Stopwatch

    func swElapsed(now: Date = Date()) -> Double {
        swAccumulated + (swStartDate.map { now.timeIntervalSince($0) } ?? 0)
    }

    func swToggle() {
        if let start = swStartDate {
            swAccumulated += Date().timeIntervalSince(start)
            swStartDate = nil
        } else {
            swStartDate = Date()
        }
        save()
    }

    func swLap() {
        guard swRunning else { return }
        laps.append(Lap(total: swElapsed()))
        save()
    }

    func swReset() {
        swAccumulated = 0
        swStartDate = nil
        laps = []
        save()
    }

    // MARK: Cities

    func addCity(_ city: City) {
        guard !cities.contains(city) else { return }
        cities.append(city)
        save()
    }

    func removeCity(_ city: City) {
        cities.removeAll { $0 == city }
        save()
    }

    func moveCities(from: IndexSet, to: Int) {
        cities.move(fromOffsets: from, toOffset: to)
        save()
    }
}
