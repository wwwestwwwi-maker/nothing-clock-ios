import SwiftUI
import UIKit

struct StopwatchView: View {
    @EnvironmentObject private var store: ClockStore
    @State private var copied = false

    private var theme: NTheme { store.theme }

    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !store.swRunning)) { context in
                let elapsed = store.swElapsed(now: context.date)
                VStack(spacing: 18) {
                    ZStack {
                        DotRing(
                            progress: (elapsed.truncatingRemainder(dividingBy: 60)) / 60,
                            dots: 60,
                            color: theme.text,
                            dimColor: theme.faint.opacity(0.55),
                            red: theme.red
                        )
                        .frame(width: 292, height: 292)

                        VStack(spacing: 12) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(store.swRunning ? theme.red : theme.faint)
                                    .frame(width: 7, height: 7)
                                Text(store.swRunning ? "ИДЁТ" : (elapsed > 0 ? "ПАУЗА" : "ГОТОВ"))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .tracking(3)
                                    .foregroundStyle(theme.muted)
                            }
                            FitDotText(
                                text: Fmt.stopwatch(elapsed),
                                maxWidth: 252,
                                color: theme.text,
                                dimColor: theme.faint.opacity(0.30)
                            )
                            if let last = store.laps.last {
                                Text("КРУГ \(store.laps.count) · \(Fmt.stopwatch(last.total))")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(theme.muted)
                            } else {
                                Text("00:00.00")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(theme.faint)
                            }
                        }
                    }
                    .padding(.top, 6)
                }
            }

            HStack(spacing: 12) {
                if store.swRunning {
                    PillButton(title: "Круг", icon: "flag", theme: theme) {
                        store.swLap()
                    }
                } else {
                    PillButton(title: "Сброс", icon: "arrow.counterclockwise", theme: theme) {
                        store.swReset()
                    }
                    .opacity(store.swElapsed() > 0 || !store.laps.isEmpty ? 1 : 0.35)
                    .disabled(store.swElapsed() == 0 && store.laps.isEmpty)
                }
                PillButton(
                    title: store.swRunning ? "Пауза" : (store.swElapsed() > 0 ? "Дальше" : "Старт"),
                    icon: store.swRunning ? "pause.fill" : "play.fill",
                    filled: true,
                    red: store.swRunning,
                    theme: theme
                ) {
                    store.swToggle()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            lapsSection
        }
    }

    @ViewBuilder
    private var lapsSection: some View {
        if store.laps.isEmpty {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "flag")
                    .font(.system(size: 20))
                    .foregroundStyle(theme.faint)
                Text("КРУГИ ПОЯВЯТСЯ ЗДЕСЬ")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(theme.faint)
            }
            Spacer()
        } else {
            HStack {
                SectionLabel(text: "Круги · \(store.laps.count)", theme: theme)
                Button {
                    UIPasteboard.general.string = lapsText()
                    copied = true
                    hapticSuccess()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(copied ? "СКОПИРОВАНО" : "КОПИРОВАТЬ")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1)
                    }
                    .foregroundStyle(copied ? theme.red : theme.muted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 8)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(store.laps.enumerated().reversed()), id: \.element.id) { index, lap in
                        lapRow(index: index, lap: lap)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
    }

    private func split(at index: Int) -> Double {
        let total = store.laps[index].total
        let prev = index > 0 ? store.laps[index - 1].total : 0
        return total - prev
    }

    private func lapRow(index: Int, lap: Lap) -> some View {
        let splits = store.laps.indices.map { split(at: $0) }
        let isFastest = store.laps.count > 1 && split(at: index) == splits.min()
        let isSlowest = store.laps.count > 1 && split(at: index) == splits.max() && !isFastest

        return HStack(spacing: 12) {
            Text(Fmt.pad(index + 1))
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(theme.muted)
                .frame(width: 34, alignment: .leading)
            Circle()
                .fill(isFastest ? theme.red : (isSlowest ? theme.faint : theme.surface2))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(Fmt.stopwatch(split(at: index)))
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.text)
                if isFastest {
                    Text("САМЫЙ БЫСТРЫЙ")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(theme.red)
                } else if isSlowest {
                    Text("САМЫЙ МЕДЛЕННЫЙ")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(theme.muted)
                }
            }
            Spacer()
            Text(Fmt.stopwatch(lap.total))
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundStyle(theme.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18).fill(theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.line, lineWidth: 1))
    }

    private func lapsText() -> String {
        var lines = ["Секундомер · \(Fmt.stopwatch(store.swElapsed()))"]
        for (index, lap) in store.laps.enumerated() {
            lines.append("Круг \(index + 1): \(Fmt.stopwatch(split(at: index))) (всего \(Fmt.stopwatch(lap.total)))")
        }
        return lines.joined(separator: "\n")
    }
}
