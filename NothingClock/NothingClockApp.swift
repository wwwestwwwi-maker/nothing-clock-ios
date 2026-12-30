import SwiftUI
import UserNotifications
import AudioToolbox
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var store: ClockStore?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        ClockStore.registerCategories()
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Notification arrives while the app is open: show the ringing screen.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let info = notification.request.content.userInfo
        Task { @MainActor in
            guard let store else { return }
            if let raw = info["alarmID"] as? String, let id = UUID(uuidString: raw),
               let alarm = store.alarms.first(where: { $0.id == id }) {
                store.ringingAlarm = alarm
            } else if let raw = info["timerID"] as? String, let id = UUID(uuidString: raw) {
                store.refreshFinishedTimers()
                if let timer = store.timers.first(where: { $0.id == id }) {
                    store.ringingTimer = timer
                }
            }
        }
        completionHandler([.sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = response.notification.request.content.userInfo
        let action = response.actionIdentifier
        Task { @MainActor in
            guard let store else { return }
            if let raw = info["alarmID"] as? String, let id = UUID(uuidString: raw),
               let alarm = store.alarms.first(where: { $0.id == id }) {
                if action == "SNOOZE" {
                    store.snooze(alarm: alarm)
                } else if action == UNNotificationDefaultActionIdentifier {
                    store.ringingAlarm = alarm
                }
                // One-time alarm turns itself off after firing.
                if alarm.weekdays.isEmpty && action != "SNOOZE" {
                    store.setAlarmEnabled(id: id, enabled: false)
                }
            }
            if let raw = info["timerID"] as? String, let id = UUID(uuidString: raw) {
                store.refreshFinishedTimers()
                if action == UNNotificationDefaultActionIdentifier,
                   let timer = store.timers.first(where: { $0.id == id }) {
                    store.ringingTimer = timer
                }
            }
        }
        completionHandler()
    }
}

@main
struct NothingClockApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = ClockStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onAppear { appDelegate.store = store }
        }
    }
}

enum ClockTab: String, CaseIterable {
    case world, alarms, stopwatch, timers

    var title: String {
        switch self {
        case .world: return "Мир"
        case .alarms: return "Будильник"
        case .stopwatch: return "Секундомер"
        case .timers: return "Таймер"
        }
    }

    var icon: String {
        switch self {
        case .world: return "globe"
        case .alarms: return "alarm"
        case .stopwatch: return "stopwatch"
        case .timers: return "timer"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: ClockStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: ClockTab = .stopwatch

    private var theme: NTheme { store.theme }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            DotTexture(theme: theme).ignoresSafeArea()

            VStack(spacing: 0) {
                header
                Group {
                    switch tab {
                    case .world: WorldView()
                    case .alarms: AlarmsView()
                    case .stopwatch: StopwatchView()
                    case .timers: TimersView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                tabBar
            }
        }
        .preferredColorScheme(store.dark ? .dark : .light)
        .sheet(item: $store.ringingAlarm) { alarm in
            RingingView(
                title: alarm.displayLabel,
                subtitle: "Будильник",
                timeText: Fmt.clock(hour: alarm.hour, minute: alarm.minute, use24h: store.use24h).0,
                snoozeTitle: "Отложить · \(alarm.snoozeMinutes) мин",
                onSnooze: { store.snooze(alarm: alarm) },
                onStop: {
                    if alarm.weekdays.isEmpty {
                        store.setAlarmEnabled(id: alarm.id, enabled: false)
                    }
                    store.ringingAlarm = nil
                }
            )
            .environmentObject(store)
            .interactiveDismissDisabled()
        }
        .sheet(item: $store.ringingTimer) { timer in
            RingingView(
                title: timer.displayLabel,
                subtitle: "Таймер завершён",
                timeText: Fmt.countdown(timer.totalSeconds),
                snoozeTitle: "+1 минута",
                onSnooze: {
                    store.addMinute(toTimer: timer.id)
                    store.ringingTimer = nil
                },
                onStop: { store.ringingTimer = nil }
            )
            .environmentObject(store)
            .interactiveDismissDisabled()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.refreshFinishedTimers(ring: true)
                Task { await store.refreshNotificationStatus() }
            }
            if phase == .background {
                store.save()
            }
        }
        .onChange(of: store.swRunning) { _, running in
            UIApplication.shared.isIdleTimerDisabled = running && store.keepAwake
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text("NOTHING")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(theme.text)
                    Circle().fill(theme.red).frame(width: 7, height: 7)
                    Text("CLOCK")
                        .font(.system(size: 15, weight: .regular, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(theme.muted)
                }
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(Self.dateText(context.date))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(theme.muted)
                        .textCase(.uppercase)
                }
            }
            Spacer()
            // 24h / 12h
            Button {
                haptic(.light)
                store.use24h.toggle()
                store.save()
                store.rescheduleAll()
            } label: {
                Text(store.use24h ? "24H" : "12H")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.text)
                    .frame(width: 48, height: 36)
                    .background(Capsule().fill(theme.surface2))
            }
            .buttonStyle(.plain)
            CircleIconButton(
                icon: store.dark ? "sun.max" : "moon",
                size: 36, theme: theme
            ) {
                store.dark.toggle()
                store.save()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private static func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EEE · d MMMM"
        return f.string(from: date)
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(ClockTab.allCases, id: \.self) { item in
                let selected = tab == item
                Button {
                    haptic(.light)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        tab = item
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: .semibold))
                        Text(item.title.uppercased())
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? theme.bg : theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        Capsule().fill(selected ? theme.text : Color.clear)
                    )
                    .overlay(alignment: .topTrailing) {
                        if item == .timers && store.timers.contains(where: { $0.isRunning }) {
                            Circle().fill(theme.red)
                                .frame(width: 7, height: 7)
                                .offset(x: -14, y: 6)
                        }
                        if item == .stopwatch && store.swRunning {
                            Circle().fill(theme.red)
                                .frame(width: 7, height: 7)
                                .offset(x: -14, y: 6)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(Capsule().fill(theme.surface))
        .overlay(Capsule().stroke(theme.line, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

// MARK: - Ringing screen

struct RingingView: View {
    @EnvironmentObject private var store: ClockStore
    let title: String
    let subtitle: String
    let timeText: String
    let snoozeTitle: String
    let onSnooze: () -> Void
    let onStop: () -> Void

    @State private var pulse = false
    private var theme: NTheme { store.theme }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            DotTexture(theme: theme).ignoresSafeArea()
            VStack(spacing: 26) {
                Spacer()
                ZStack {
                    DotRing(
                        progress: 1, dots: 48,
                        color: theme.red, dimColor: theme.faint.opacity(0.5),
                        redTip: false
                    )
                    .frame(width: 210, height: 210)
                    .scaleEffect(pulse ? 1.05 : 0.97)
                    Image(systemName: "alarm.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(theme.red)
                }
                VStack(spacing: 10) {
                    Text(subtitle.uppercased())
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(theme.red)
                    FitDotText(
                        text: timeText, maxWidth: 300,
                        color: theme.text, dimColor: theme.faint.opacity(0.35)
                    )
                    Text(title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(theme.text)
                        .multilineTextAlignment(.center)
                }
                Spacer()
                VStack(spacing: 12) {
                    PillButton(title: snoozeTitle, icon: "zzz", theme: theme) { onSnooze() }
                    PillButton(title: "Выключить", icon: "xmark", filled: true, red: true, theme: theme) {
                        onStop()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .task {
            // Repeat sound + vibration while the ringing screen is up.
            while !Task.isCancelled {
                AudioServicesPlaySystemSound(1005)
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                try? await Task.sleep(nanoseconds: 1_400_000_000)
            }
        }
    }
}
