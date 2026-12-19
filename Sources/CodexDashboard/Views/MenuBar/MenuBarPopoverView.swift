import AppKit
import CodexMetricsCore
import SwiftUI

enum MenuBarPopoverCommand: String {
    case openDashboard
    case quitProduct
}

struct MenuBarDashboardView: View {
    @EnvironmentObject private var store: MenuBarStore
    let onCommand: (MenuBarPopoverCommand) -> Void
    let onSettingsOpened: () -> Void
    @AppStorage(DashboardPreferences.showQuotaFiveHourAlertMarkerKey, store: DashboardPreferences.sharedDefaults()) private var showFiveHourAlertMarker = false
    @AppStorage(DashboardPreferences.quotaFiveHourAlertRemainingPercentKey, store: DashboardPreferences.sharedDefaults()) private var fiveHourAlertRemainingPercent = 80.0
    @AppStorage(DashboardPreferences.showQuotaWeeklyAlertMarkerKey, store: DashboardPreferences.sharedDefaults()) private var showWeeklyAlertMarker = false
    @AppStorage(DashboardPreferences.quotaWeeklyAlertRemainingPercentKey, store: DashboardPreferences.sharedDefaults()) private var weeklyAlertRemainingPercent = 80.0
    @AppStorage(DashboardPreferences.menuBarUsageTrendMetricKey, store: DashboardPreferences.sharedDefaults()) private var usageTrendMetricRawValue = MenuUsageTrendMetric.cost.rawValue
    @State private var showingBankedResetDetails = false

    private struct MarkerState {
        let enabled: Binding<Bool>
        let remainingPercent: Binding<Double>
    }

    private var usageTrendMetric: Binding<MenuUsageTrendMetric> {
        Binding(
            get: { MenuUsageTrendMetric(rawValue: usageTrendMetricRawValue) ?? .cost },
            set: { usageTrendMetricRawValue = $0.rawValue }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            if let windows = store.subscription?.windows, !windows.isEmpty {
                sectionDivider
                quotaSection(windows)
            }

            sectionDivider
            usageTrend

            sectionDivider
            HStack(spacing: 0) {
                MenuBarActionButton(
                    title: "Open Dashboard",
                    systemImage: "rectangle.grid.2x2.fill",
                    tint: .teal
                ) {
                    onCommand(.openDashboard)
                }
                toolbarDivider
                MenuBarSettingsLink(action: onSettingsOpened)
                toolbarDivider
                MenuBarActionButton(
                    title: "Quit CodexDashboard",
                    systemImage: "power",
                    tint: .red
                ) {
                    onCommand(.quitProduct)
                }
                .keyboardShortcut("q", modifiers: .command)
            }
            .frame(height: 44)
            .background(Color.primary.opacity(0.025))
        }
        .frame(width: 410)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.separator.opacity(0.55), lineWidth: 0.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var sectionDivider: some View {
        Rectangle()
            .fill(.separator.opacity(0.5))
            .frame(height: 0.5)
    }

    private var toolbarDivider: some View {
        Rectangle()
            .fill(.separator.opacity(0.45))
            .frame(width: 0.5, height: 24)
    }

    private var header: some View {
        HStack(spacing: 10) {
            MenuBarAppIcon(statusColor: headerQuotaColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.account?.email ?? "CodexDashboard")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .textSelection(.enabled)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(planLabel)
                    if let bankedResets = store.bankedResets, bankedResets.availableCount > 0 {
                        bankedResetSummary(bankedResets)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if store.isBusy { ProgressView().controlSize(.small) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var headerQuotaColor: Color? {
        guard let remaining = store.subscription?.windows.max(by: {
            $0.windowMinutes < $1.windowMinutes
        })?.remainingPercent else { return nil }
        return quotaColor(for: remaining)
    }

    private var planLabel: String {
        let providerName = store.subscriptionProvider == .sub2API ? "sub2api" : "ChatGPT"
        if let plan = store.subscription?.displayPlan { return "\(providerName) \(plan)" }
        if let plan = store.account?.planType { return "\(providerName) \(CodexPlanDisplay.name(for: plan))" }
        return "Plan not reported"
    }

    private func bankedResetSummary(_ snapshot: BankedResetSnapshot) -> some View {
        HStack(spacing: 4) {
            Text("(Resets: \(snapshot.availableCount.formatted())")
            Image(systemName: "info.circle")
                .font(.system(size: 9, weight: .semibold))
            Text(")")
        }
        .foregroundStyle(.teal)
        .contentShape(Rectangle())
        .onHover { isHovering in
            showingBankedResetDetails = isHovering
        }
        .popover(isPresented: $showingBankedResetDetails, arrowEdge: .bottom) {
            bankedResetDetails(snapshot)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Resets: \(snapshot.availableCount)")
        .accessibilityHint("Shows reset expiry details when hovered")
    }

    private func bankedResetDetails(_ snapshot: BankedResetSnapshot) -> some View {
        let credits = snapshot.credits ?? []
        let countColumnWidth: CGFloat = 56

        return VStack(alignment: .leading, spacing: 10) {
            Text("Total: \(snapshot.availableCount.formatted())")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.teal)

            if !credits.isEmpty {
                Divider()

                HStack(spacing: 12) {
                    Text("COUNT")
                        .frame(width: countColumnWidth, alignment: .leading)
                    Text("EXPIRES AT")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

                ForEach(credits) { credit in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("1")
                            .monospacedDigit()
                            .frame(width: countColumnWidth, alignment: .leading)
                        if let expiresAt = credit.expiresAt {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(expiresAt, style: .relative)
                                Text(expiresAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text("—")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .font(.subheadline)
                }
            } else {
                HStack(spacing: 12) {
                    Text(snapshot.availableCount.formatted())
                        .monospacedDigit()
                        .frame(width: countColumnWidth, alignment: .leading)
                    Text("—")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.subheadline)
            }
        }
        .padding(14)
        .frame(width: 260, alignment: .leading)
    }

    private func quotaSection(_ windows: [UsageQuotaWindow]) -> some View {
        let orderedWindows = windows.sorted { $0.windowMinutes > $1.windowMinutes }

        return VStack(spacing: 0) {
            ForEach(Array(orderedWindows.enumerated()), id: \.element.id) { index, window in
                if index > 0 {
                    sectionDivider
                }
                quotaRow(window, marker: markerState(for: window))
            }
        }
    }

    private func markerState(for window: UsageQuotaWindow) -> MarkerState? {
        switch window.windowMinutes {
        case 300:
            return MarkerState(
                enabled: $showFiveHourAlertMarker,
                remainingPercent: thresholdBinding(
                    $fiveHourAlertRemainingPercent,
                    enabled: $showFiveHourAlertMarker
                )
            )
        case 10_080:
            return MarkerState(
                enabled: $showWeeklyAlertMarker,
                remainingPercent: thresholdBinding(
                    $weeklyAlertRemainingPercent,
                    enabled: $showWeeklyAlertMarker
                )
            )
        default:
            return nil
        }
    }

    private func thresholdBinding(
        _ value: Binding<Double>,
        enabled: Binding<Bool>
    ) -> Binding<Double> {
        Binding(
            get: { value.wrappedValue },
            set: { newValue in
                value.wrappedValue = newValue
                enabled.wrappedValue = newValue > 0 && newValue < 100
            }
        )
    }

    private func quotaRow(_ window: UsageQuotaWindow, marker: MarkerState?) -> some View {
        let supportsMarker = marker != nil
        let marker = marker ?? MarkerState(
            enabled: .constant(false),
            remainingPercent: .constant(80)
        )
        let markerThreshold = marker.remainingPercent.wrappedValue
        let markerEnabled = marker.enabled.wrappedValue && markerThreshold > 0 && markerThreshold < 100

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.displayName)
                    .font(.headline.weight(.semibold))
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(window.remainingPercent.formatted(.number.precision(.fractionLength(0))))%")
                        .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(quotaColor(for: window.remainingPercent))
                    Text("remaining")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            QuotaRemainingBar(
                remainingPercent: window.remainingPercent,
                alertRemainingPercent: marker.remainingPercent,
                showsAlertMarker: markerEnabled
            )
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Resets \(window.resetsAt, style: .relative)")
                    Text(window.resetsAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                if markerEnabled {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(.red)
                            .frame(width: 5, height: 5)
                        Text("Attention at \(marker.remainingPercent.wrappedValue.formatted(.number.precision(.fractionLength(0))))%")
                            .monospacedDigit()
                    }
                    .foregroundStyle(.secondary)
                    Button("Remove") {
                        marker.enabled.wrappedValue = false
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                } else if supportsMarker {
                    Button("Set attention marker") {
                        if markerThreshold <= 0 || markerThreshold >= 100 {
                            marker.remainingPercent.wrappedValue = 80
                        }
                        marker.enabled.wrappedValue = true
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    private var usageTrend: some View {
        let calendar = store.analyticsCalendar
        let now = Date.now
        let todayInterval = calendar.dateInterval(of: .day, for: now)
            ?? DateInterval(start: calendar.startOfDay(for: now), duration: 86_400)
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: now) ?? todayInterval
        let today = store.menuBarAggregate(in: todayInterval)
        let week = store.menuBarAggregate(in: weekInterval)
        let last7Days = store.menuBarAggregate(in: menuUsageRollingInterval(days: 7, now: now, calendar: calendar))
        let last30Days = store.menuBarAggregate(in: menuUsageRollingInterval(days: 30, now: now, calendar: calendar))
        let trendDates = menuUsageTrendDates(now: now, calendar: calendar)

        return MenuUsageTrendView(
            metric: usageTrendMetric,
            days: trendUsageDays(on: trendDates, calendar: calendar),
            currentWeek: weekInterval,
            todayDate: calendar.startOfDay(for: now),
            today: MenuUsageSummary(aggregate: today),
            weekCost: week.estimatedCost,
            last7Days: MenuUsageSummary(aggregate: last7Days),
            last30Days: MenuUsageSummary(aggregate: last30Days)
        )
    }

    private func trendUsageDays(on dates: [Date], calendar: Calendar) -> [MenuUsageDay] {
        let dailyByStart = Dictionary(store.menuBarDaily.map { (calendar.startOfDay(for: $0.start), $0) }) { _, latest in latest }
        return dates.map { date in
            let start = calendar.startOfDay(for: date)
            return MenuUsageDay(date: start, period: dailyByStart[start])
        }
    }
}

func menuUsageRollingInterval(days: Int, now: Date, calendar: Calendar) -> DateInterval {
    let today = calendar.dateInterval(of: .day, for: now)
        ?? DateInterval(start: calendar.startOfDay(for: now), duration: 86_400)
    let start = calendar.date(byAdding: .day, value: -(days - 1), to: today.start) ?? today.start
    return DateInterval(start: start, end: today.end.addingTimeInterval(-1))
}

func menuUsageTrendDates(now: Date, calendar: Calendar) -> [Date] {
    let today = calendar.startOfDay(for: now)
    return (-30...7).compactMap { offset in
        calendar.date(byAdding: .day, value: offset, to: today)
    }
}

private enum MenuUsageTrendMetric: String, CaseIterable, Identifiable {
    case cost = "Cost"
    case tokens = "Tokens"

    var id: String { rawValue }
}

private struct MenuUsageDay: Identifiable {
    let date: Date
    let period: PeriodMetric?

    var id: Date { date }
}

private struct MenuUsageSummary {
    let cost: Decimal
    let tokens: Int64
    let tools: Int
    let skills: Int

    init(aggregate: MenuBarUsageAggregate) {
        cost = aggregate.estimatedCost
        tokens = aggregate.usage.total
        tools = aggregate.toolCalls
        skills = aggregate.skillCalls
    }
}

private struct MenuUsageTrendView: View {
    @Binding var metric: MenuUsageTrendMetric
    @State private var hoveredDay: Date?
    let days: [MenuUsageDay]
    let currentWeek: DateInterval
    let todayDate: Date
    let today: MenuUsageSummary
    let weekCost: Decimal
    let last7Days: MenuUsageSummary
    let last30Days: MenuUsageSummary

    // MenuBarExtra measures its content before the popover has a stable window
    // width. Keep this view's layout finite during that first measurement pass.
    private let contentWidth: CGFloat = 362
    private let barSpacing: CGFloat = 3
    private let comparisonTrailingWidth: CGFloat = 71
    private let comparisonBarWidth: CGFloat = 33

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .foregroundStyle(.teal)
                    Text(hoveredDayLabel ?? insightLabel)
                        .foregroundStyle(.secondary)
                }
                .font(.caption2.weight(.medium))
                .accessibilityElement(children: .combine)

                Spacer(minLength: 8)

                Picker("Usage chart metric", selection: $metric) {
                    ForEach(MenuUsageTrendMetric.allCases) { metric in
                        Text(metric.rawValue.uppercased()).tag(metric)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.mini)
                .frame(width: 132)
            }

            VStack(spacing: 5) {
                monthBars
                monthAxis
                weekSpanMarker
            }

            Divider().opacity(0.55)

            VStack(spacing: 8) {
                comparisonHeader
                comparisonRow("TODAY", summary: today, tint: .cyan)
                comparisonRow("LAST 7D", summary: last7Days, tint: .teal)
                comparisonRow("LAST 30D", summary: last30Days, tint: .secondary)
            }
        }
        .frame(width: contentWidth)
        .padding(14)
        .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.separator.opacity(0.38), lineWidth: 0.5)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
    }

    private var monthBars: some View {
        let barWidth = resolvedBarWidth
        return HStack(alignment: .bottom, spacing: barSpacing) {
            ForEach(days) { day in
                let height = barHeight(for: day)
                let isToday = day.date == todayDate
                let isFuture = day.date > todayDate
                let isThisWeek = currentWeek.contains(day.date)

                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(isFuture ? Color.clear : barColor(isToday: isToday, isThisWeek: isThisWeek))
                    .overlay {
                        if isFuture {
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .stroke(isThisWeek ? Color.teal.opacity(0.52) : Color.secondary.opacity(0.28), lineWidth: 0.7)
                        }
                    }
                    .frame(width: barWidth, height: height)
                    .overlay(alignment: .top) {
                        if isToday {
                            Circle()
                                .fill(.cyan)
                                .frame(width: 6, height: 6)
                                .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1))
                                .shadow(color: .cyan.opacity(0.65), radius: 4)
                                .offset(y: -5)
                        }
                    }
                    .accessibilityLabel(day.date.formatted(date: .long, time: .omitted))
                    .accessibilityValue(dayValueLabel(day))
                    .onHover { isHovering in
                        if isHovering {
                            hoveredDay = day.date
                        } else if hoveredDay == day.date {
                            hoveredDay = nil
                        }
                    }
            }
        }
        .frame(width: contentWidth, height: 78, alignment: .bottom)
    }

    private var monthAxis: some View {
        ZStack {
            ForEach(axisDates.filter { $0 != todayDate }, id: \.self) { date in
                Text(axisLabel(for: date))
                    .position(x: axisLabelX(for: date, halfWidth: 16), y: 5)
            }

            Text("TODAY \(todayDate.formatted(.dateTime.day()))")
                .foregroundStyle(.cyan)
                .position(x: axisLabelX(for: todayDate, halfWidth: 24), y: 5)
        }
        .frame(width: contentWidth, height: 10)
        .font(.system(size: 8, weight: .medium).monospacedDigit())
        .foregroundStyle(.tertiary)
    }

    private var weekSpanMarker: some View {
        let startIndex = days.firstIndex { currentWeek.contains($0.date) } ?? 0
        let endIndex = days.lastIndex { currentWeek.contains($0.date) } ?? startIndex
        let startX = CGFloat(startIndex) * (resolvedBarWidth + barSpacing)
        let spanWidth = CGFloat(endIndex - startIndex + 1) * resolvedBarWidth
            + CGFloat(max(0, endIndex - startIndex)) * barSpacing

        return HStack(spacing: 0) {
            Color.clear.frame(width: startX)
            CompactWeekMarker(cost: weekCost)
                .frame(width: spanWidth, height: 24)
            Spacer(minLength: 0)
        }
        .frame(width: contentWidth, height: 24)
        .accessibilityHidden(true)
    }

    private var comparisonHeader: some View {
        HStack(spacing: 5) {
            Text("").frame(width: 66)
            Text("COST").frame(width: 90, alignment: .trailing)
            Text("TOKENS").frame(width: 44, alignment: .trailing)
            Text("TOOLS").frame(width: 32, alignment: .trailing)
            Text("SKILLS").frame(width: 34, alignment: .trailing)
            Text("30D %").frame(width: comparisonTrailingWidth, alignment: .trailing)
        }
        .font(.system(size: 7.5, weight: .bold))
        .tracking(0.25)
        .foregroundStyle(.tertiary)
    }

    private func comparisonRow(_ title: String, summary: MenuUsageSummary, tint: Color) -> some View {
        let share = monthShare(for: summary)
        let shareLabel = monthShareLabel(share)
        return HStack(spacing: 5) {
            HStack(spacing: 5) {
                Circle().fill(tint).frame(width: 6, height: 6)
                Text(title)
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(title == "LAST 30D" ? .secondary : tint)
            .frame(width: 66, alignment: .leading)

            Text(MetricFormatters.currency(summary.cost))
                .lineLimit(1)
                .frame(width: 90, alignment: .trailing)
            Text(MetricFormatters.compactNumber(summary.tokens))
                .frame(width: 44, alignment: .trailing)
            Text(summary.tools.formatted(.number.notation(.compactName)))
                .frame(width: 32, alignment: .trailing)
            Text(summary.skills.formatted(.number.notation(.compactName)))
                .frame(width: 34, alignment: .trailing)

            HStack(spacing: 4) {
                Text(shareLabel)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(width: 34, alignment: .trailing)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule().fill(tint.opacity(0.85))
                        .frame(width: comparisonBarWidth * min(1, max(0, share)))
                }
                .frame(width: comparisonBarWidth, height: 4)
            }
            .frame(width: comparisonTrailingWidth)
        }
        .font(.system(size: 11, weight: .medium).monospacedDigit())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(MetricFormatters.currency(summary.cost)), \(MetricFormatters.compactNumber(summary.tokens)) tokens, \(summary.tools) tools, \(summary.skills) skills, \(shareLabel) of the last 30 days")
    }

    private func barValue(_ day: MenuUsageDay) -> Double {
        guard let period = day.period else { return 0 }
        return switch metric {
        case .cost: NSDecimalNumber(decimal: period.estimatedCost).doubleValue
        case .tokens: Double(period.usage.total)
        }
    }

    private var resolvedBarWidth: CGFloat {
        let count = CGFloat(max(1, days.count))
        return max(1, (contentWidth - barSpacing * (count - 1)) / count)
    }

    private var axisDates: [Date] {
        [0, 7, 14, 21, days.count - 1].compactMap { index in
            days.indices.contains(index) ? days[index].date : nil
        }
    }

    private func axisLabelX(for date: Date, halfWidth: CGFloat) -> CGFloat {
        let index = CGFloat(days.firstIndex { $0.date == date } ?? 0)
        let barCenter = index * (resolvedBarWidth + barSpacing) + resolvedBarWidth / 2
        return min(max(barCenter, halfWidth), contentWidth - halfWidth)
    }

    private func summaryValue(_ summary: MenuUsageSummary) -> Double {
        return switch metric {
        case .cost: NSDecimalNumber(decimal: summary.cost).doubleValue
        case .tokens: Double(summary.tokens)
        }
    }

    private func barHeight(for day: MenuUsageDay) -> CGFloat {
        guard day.date <= todayDate else { return 5 }
        let maximum = max(1, days.lazy.filter { $0.date <= todayDate }.map(barValue).max() ?? 0)
        let fraction = min(1, max(0, barValue(day) / maximum))
        // Daily usage is naturally spiky. A square-root scale keeps outliers
        // dominant without flattening the rest of the month's trend into noise.
        return max(3, 68 * sqrt(fraction))
    }

    private func barColor(isToday: Bool, isThisWeek: Bool) -> Color {
        if isToday { return .cyan }
        if isThisWeek { return .teal.opacity(0.82) }
        return .secondary.opacity(0.36)
    }

    private func monthShare(for summary: MenuUsageSummary) -> Double {
        let denominator = summaryValue(last30Days)
        guard denominator > 0 else { return 0 }
        return min(1, max(0, summaryValue(summary) / denominator))
    }

    private func monthShareLabel(_ share: Double) -> String {
        let fractionDigits = share > 0 && share < 0.01 ? 1 : 0
        return share.formatted(.percent.precision(.fractionLength(fractionDigits)))
    }

    private var insightLabel: String {
        let average = summaryValue(last30Days) / 30
        guard average > 0 else { return "No usage recorded in the last 30 days" }
        let ratio = summaryValue(today) / average
        return "Today is \(ratio.formatted(.number.precision(.fractionLength(1))))× daily avg"
    }

    private var hoveredDayLabel: String? {
        guard let hoveredDay,
              let day = days.first(where: { $0.date == hoveredDay }) else { return nil }
        let date = day.date.formatted(.dateTime.month(.abbreviated).day())
        return "\(date): \(dayValueLabel(day))"
    }

    private func axisLabel(for date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day()).uppercased()
    }

    private func dayValueLabel(_ day: MenuUsageDay) -> String {
        switch metric {
        case .cost: return MetricFormatters.preciseCurrency(day.period?.estimatedCost ?? 0)
        case .tokens: return "\(MetricFormatters.compactNumber(day.period?.usage.total ?? 0)) tokens"
        }
    }
}

private struct CompactWeekMarker: View {
    let cost: Decimal

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 4) {
                Rectangle().frame(height: 0.5)
                Text("THIS WEEK")
                    .tracking(0.35)
                    .fixedSize()
                Rectangle().frame(height: 0.5)
            }
            .overlay {
                HStack {
                    Rectangle().frame(width: 0.5, height: 7)
                    Spacer(minLength: 0)
                    Rectangle().frame(width: 0.5, height: 7)
                }
            }

            Text(MetricFormatters.currency(cost))
                .monospacedDigit()
                .fixedSize()
        }
        .font(.system(size: 7, weight: .bold))
        .foregroundStyle(.cyan)
    }
}

private struct QuotaRemainingBar: View {
    let remainingPercent: Double
    @Binding var alertRemainingPercent: Double
    let showsAlertMarker: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDraggingAlert = false

    private var fraction: Double {
        min(1, max(0, remainingPercent / 100))
    }

    private var color: Color { quotaColor(for: remainingPercent) }

    private var alertRemainingFraction: Double {
        min(1, max(0, alertRemainingPercent / 100))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.09))
                    .frame(height: 6)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.72), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: proxy.size.width * fraction)
                    .frame(height: 6)
                    .shadow(color: color.opacity(0.2), radius: 3)

                if showsAlertMarker {
                    alertMarker
                        .position(
                            x: markerX(in: proxy.size.width),
                            y: proxy.size.height / 2
                        )
                }
            }
            .contentShape(Rectangle())
            .gesture(alertDragGesture(width: proxy.size.width))
        }
        .frame(height: 14)
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: fraction)
        .animation(
            reduceMotion || isDraggingAlert ? nil : .snappy(duration: 0.2),
            value: alertRemainingFraction
        )
        .onHover { isHovering in
            guard showsAlertMarker else { return }
            if isHovering {
                NSCursor.resizeLeftRight.push()
            } else {
                NSCursor.pop()
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Quota remaining")
        .accessibilityValue(accessibilityValue)
        .accessibilityAdjustableAction { direction in
            guard showsAlertMarker else { return }
            switch direction {
            case .increment:
                alertRemainingPercent = min(100, alertRemainingPercent + 1)
            case .decrement:
                alertRemainingPercent = max(0, alertRemainingPercent - 1)
            @unknown default:
                break
            }
        }
    }

    private var alertMarker: some View {
        Capsule()
            .fill(.red)
            .frame(width: 1.4, height: 14)
        .frame(width: 12, height: 14)
    }

    private func markerX(in width: CGFloat) -> CGFloat {
        min(max(4, width * alertRemainingFraction), max(4, width - 4))
    }

    private func alertDragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard showsAlertMarker, width > 0 else { return }
                isDraggingAlert = true
                let remainingFraction = min(1, max(0, value.location.x / width))
                alertRemainingPercent = min(100, max(0, (remainingFraction * 100).rounded()))
            }
            .onEnded { _ in
                isDraggingAlert = false
            }
    }

    private var accessibilityValue: String {
        let remaining = remainingPercent.formatted(.percent.scale(1).precision(.fractionLength(0)))
        guard showsAlertMarker else { return remaining }
        let alert = alertRemainingPercent.formatted(.number.precision(.fractionLength(0)))
        return "\(remaining) remaining, alert marker at \(alert)% remaining"
    }
}

private func quotaColor(for remainingPercent: Double) -> Color {
    switch remainingPercent {
    case ...10: .red
    case ...25: .orange
    default: .teal
    }
}

private struct MenuBarAppIcon: View {
    let statusColor: Color?

    @MainActor
    private static let cachedAppIcon: NSImage = {
        let original = NSApp.applicationIconImage
            ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        let size = NSSize(width: 32, height: 32)
        let image = NSImage(size: size)
        image.lockFocus()
        original.draw(in: NSRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1.0)
        image.unlockFocus()
        return image
    }()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(nsImage: Self.cachedAppIcon)
                .resizable()
                .interpolation(.high)
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 2.5, y: 1)

            if let statusColor {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                    .overlay {
                        Circle().stroke(Color.black.opacity(0.22), lineWidth: 0.5)
                    }
                    .padding(1.5)
                    .background(.ultraThickMaterial, in: Circle())
                    .offset(x: 1, y: 1)
            }
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }
}

private struct MenuBarActionButton: View {
    let title: String
    let systemImage: String
    var tint: Color = .secondary
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isHovering ? tint : Color.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    isHovering ? tint.opacity(0.11) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .contentShape(Rectangle())
                .padding(5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}

private struct MenuBarSettingsLink: View {
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        SettingsLink {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 14, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    isHovering ? Color.secondary.opacity(0.11) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .contentShape(Rectangle())
                .padding(5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded(action))
        .focusEffectDisabled()
        .onHover { isHovering = $0 }
        .help("Settings")
        .accessibilityLabel("Settings")
    }
}
