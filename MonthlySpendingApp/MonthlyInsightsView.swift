import Charts
import SwiftUI

struct MonthlyInsightsView: View {
    let entries: [SpendingEntry]

    private let currentMonth = Calendar.current.dateInterval(of: .month, for: Date()) ?? DateInterval(start: Date(), duration: 0)
    private let colors: [Color] = [
        .sage,
        .blue,
        .orange,
        .purple,
        .pink,
        .teal,
        .indigo
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    trendCard
                    ringCard(title: "By Category", emptyText: "Add categories to see breakdown", slices: categorySlices)
                    ringCard(title: "By Place", emptyText: "Add places to see breakdown", slices: placeSlices)
                }
                .padding(16)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Monthly Insights")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Current Month")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(Date.now, format: .dateTime.month(.wide).year())
                    .font(.title2.weight(.bold))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("Total")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(monthTotal, format: .currency(code: Locale.current.currency?.identifier ?? "USD"))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.sage)
            }
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 7)
    }

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Spending Trend")
                .font(.headline)

            if monthlyTrend.isEmpty {
                EmptyChartView(text: "Add spending entries to see monthly trend")
            } else {
                Chart(monthlyTrend) { item in
                    BarMark(
                        x: .value("Month", item.label),
                        y: .value("Total", item.amount)
                    )
                    .foregroundStyle(item.isCurrentMonth ? Color.sage : Color.sage.opacity(0.35))
                    .cornerRadius(7)
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 210)
            }
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 7)
    }

    private func ringCard(title: String, emptyText: String, slices: [SpendingSlice]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)

            if slices.isEmpty {
                EmptyChartView(text: emptyText)
            } else {
                Chart(slices) { slice in
                    SectorMark(
                        angle: .value("Amount", slice.amount),
                        innerRadius: .ratio(0.58),
                        angularInset: 2
                    )
                    .foregroundStyle(color(for: slice.index))
                }
                .frame(height: 220)

                VStack(spacing: 10) {
                    ForEach(slices) { slice in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(color(for: slice.index))
                                .frame(width: 10, height: 10)

                            Text(slice.name)
                                .font(.subheadline)
                                .lineLimit(1)

                            Spacer()

                            Text(slice.percent, format: .percent.precision(.fractionLength(0)))
                                .font(.subheadline.weight(.semibold))

                            Text(slice.amount, format: .currency(code: Locale.current.currency?.identifier ?? "USD"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 7)
    }

    private var monthlyTrend: [MonthlyTotal] {
        let calendar = Calendar.current
        let monthStart = calendar.dateInterval(of: .month, for: Date())?.start ?? Date()

        return (0..<6)
            .compactMap { offset in
                calendar.date(byAdding: .month, value: -offset, to: monthStart)
            }
            .reversed()
            .map { month in
                let interval = calendar.dateInterval(of: .month, for: month)
                let total = entries
                    .filter { entry in
                        guard let date = entry.date, let interval else { return false }
                        return interval.contains(date)
                    }
                    .reduce(0.0) { partial, entry in
                        partial + doubleValue(for: entry.amount)
                    }

                return MonthlyTotal(
                    id: month,
                    label: month.formatted(.dateTime.month(.abbreviated)),
                    amount: total,
                    isCurrentMonth: calendar.isDate(month, equalTo: Date(), toGranularity: .month)
                )
            }
    }

    private var currentMonthEntries: [SpendingEntry] {
        entries.filter { entry in
            guard let date = entry.date else { return false }
            return currentMonth.contains(date)
        }
    }

    private var monthTotal: Double {
        currentMonthEntries.reduce(0.0) { partial, entry in
            partial + doubleValue(for: entry.amount)
        }
    }

    private var categorySlices: [SpendingSlice] {
        slices(groupedBy: { $0.category.isEmpty ? "Uncategorized" : $0.category })
    }

    private var placeSlices: [SpendingSlice] {
        slices(groupedBy: { $0.place.isEmpty ? "Unknown" : $0.place })
    }

    private func slices(groupedBy key: (SpendingEntry) -> String) -> [SpendingSlice] {
        let grouped = Dictionary(grouping: currentMonthEntries, by: key)
        let totals = grouped
            .map { name, entries in
                (name: name, amount: entries.reduce(0.0) { $0 + doubleValue(for: $1.amount) })
            }
            .filter { $0.amount > 0 }
            .sorted { $0.amount > $1.amount }

        let total = totals.reduce(0.0) { $0 + $1.amount }
        guard total > 0 else { return [] }

        return totals.enumerated().map { index, item in
            SpendingSlice(
                id: item.name,
                index: index,
                name: item.name,
                amount: item.amount,
                percent: item.amount / total
            )
        }
    }

    private func doubleValue(for amount: Decimal?) -> Double {
        guard let amount else { return 0 }
        return NSDecimalNumber(decimal: amount).doubleValue
    }

    private func color(for index: Int) -> Color {
        colors[index % colors.count]
    }
}

private struct MonthlyTotal: Identifiable {
    let id: Date
    let label: String
    let amount: Double
    let isCurrentMonth: Bool
}

private struct SpendingSlice: Identifiable {
    let id: String
    let index: Int
    let name: String
    let amount: Double
    let percent: Double
}

private struct EmptyChartView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 160)
            .background(Color.appBackground, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    MonthlyInsightsView(entries: [
        SpendingEntry(date: Date(), amount: 40, category: "Grocery", place: "Costco"),
        SpendingEntry(date: Date(), amount: 22, category: "Restaurant", place: "Other"),
        SpendingEntry(date: Date(), amount: 16, category: "Transportation", place: "Safeway")
    ])
}
