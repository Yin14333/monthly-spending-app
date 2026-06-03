import SwiftUI

struct ContentView: View {
    @State private var store = SpendingStore()
    @State private var keypadEntry: SpendingEntry?
    @State private var customField: CustomField?
    @State private var customText = ""
    @State private var isSelectingRows = false
    @State private var selectedEntryIDs: Set<UUID> = []
    @State private var swipedEntryID: UUID?
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var showingInsights = false
    @State private var pendingUndo: DeletedSpendingBatch?
    @FocusState private var bannerFocused: Bool

    private let amountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        monthHeader
                        bannerCard
                        spendingTable
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, isSelectingRows ? 150 : 110)
                }

                bottomBar
            }
            .navigationTitle("Monthly Spending")
            .sheet(isPresented: $showingInsights) {
                MonthlyInsightsView(entries: store.entries)
            }
            .sheet(item: $keypadEntry) { entry in
                NumberKeypadSheet(
                    initialAmount: entry.amount,
                    onCancel: { keypadEntry = nil },
                    onSave: { amount in
                        store.updateAmount(for: entry.id, amount: amount)
                        keypadEntry = nil
                    }
                )
                .presentationDetents([.height(390)])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: $customField) { field in
                CustomInputSheet(
                    title: field.title,
                    placeholder: field.placeholder,
                    text: $customText,
                    onCancel: {
                        customField = nil
                        customText = ""
                    },
                    onSave: {
                        saveCustomField(field)
                    }
                )
                .presentationDetents([.height(230)])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Current Month")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(Date.now, format: .dateTime.month(.wide).year())
                    .font(.title2.weight(.bold))
            }

            Spacer()

            Button {
                showingInsights = true
            } label: {
                Image(systemName: "calendar")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.sage)
                    .frame(width: 44, height: 44)
                    .background(Color.sage.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
        }
    }

    private var bannerCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "quote.opening")
                .font(.headline)
                .foregroundStyle(Color.sage)

            TextField("Add your money reminder", text: $store.bannerText, axis: .vertical)
                .font(.headline)
                .focused($bannerFocused)
                .submitLabel(.done)

            Button {
                bannerFocused.toggle()
            } label: {
                Image(systemName: bannerFocused ? "checkmark.circle.fill" : "pencil.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.sage)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 8)
    }

    private var spendingTable: some View {
        VStack(spacing: 0) {
            tableHeader

            ForEach(store.visibleEntries) { entry in
                let isRealEntry = store.entries.contains { $0.id == entry.id }

                SpendingRowView(
                    entry: entry,
                    categories: store.categories,
                    places: store.places,
                    amountText: amountText(for: entry.amount),
                    dateText: dateText(for: entry.date),
                    isSelecting: isSelectingRows,
                    isSelected: selectedEntryIDs.contains(entry.id),
                    canSelect: isRealEntry,
                    isSwipeOpen: swipedEntryID == entry.id,
                    onAmountTap: {
                        guard !isSelectingRows else {
                            toggleSelection(for: entry)
                            return
                        }
                        swipedEntryID = nil
                        keypadEntry = entry
                    },
                    onCategorySelect: { category in
                        guard !isSelectingRows else { return }
                        store.updateCategory(for: entry.id, category: category)
                    },
                    onCustomCategory: {
                        guard !isSelectingRows else { return }
                        customText = ""
                        customField = .category(entry.id)
                    },
                    onPlaceSelect: { place in
                        guard !isSelectingRows else { return }
                        store.updatePlace(for: entry.id, place: place)
                    },
                    onCustomPlace: {
                        guard !isSelectingRows else { return }
                        customText = ""
                        customField = .place(entry.id)
                    },
                    onRowTap: {
                        guard isSelectingRows else { return }
                        toggleSelection(for: entry)
                    },
                    onRowLongPress: {
                        guard isRealEntry else { return }
                        beginSelection(with: entry.id)
                    },
                    onSwipeOpen: {
                        guard isRealEntry, !isSelectingRows else { return }
                        swipedEntryID = entry.id
                    },
                    onSwipeClose: {
                        if swipedEntryID == entry.id {
                            swipedEntryID = nil
                        }
                    },
                    onDelete: {
                        registerDeletedBatch(store.deleteEntry(id: entry.id))
                        selectedEntryIDs.remove(entry.id)
                        if swipedEntryID == entry.id {
                            swipedEntryID = nil
                        }
                    }
                )
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: RowFramePreferenceKey.self,
                            value: isRealEntry ? [entry.id: proxy.frame(in: .named("spendingTable"))] : [:]
                        )
                    }
                }
                Divider().padding(.leading, 12)
            }
        }
        .coordinateSpace(name: "spendingTable")
        .onPreferenceChange(RowFramePreferenceKey.self) { frames in
            rowFrames = frames
        }
        .simultaneousGesture(selectionDragGesture)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 7)
    }

    private var tableHeader: some View {
        HStack(spacing: 8) {
            if isSelectingRows {
                Color.clear.frame(width: 28)
            }
            TableHeaderCell("DATE", width: 62)
            TableHeaderCell("SPENDING", minWidth: 86)
            TableHeaderCell("CATEGORY", minWidth: 96)
            TableHeaderCell("PLACE", minWidth: 76)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(Color.sage.opacity(0.10))
    }

    @ViewBuilder
    private var bottomBar: some View {
        if isSelectingRows {
            selectionBar
        } else if pendingUndo != nil {
            undoBar
        } else {
            totalBar
        }
    }

    private var selectionBar: some View {
        HStack(spacing: 12) {
            Button("Cancel") {
                endSelection()
            }
            .buttonStyle(.bordered)
            .tint(Color.secondary)

            Spacer()

            Text("\(selectedEntryIDs.count) selected")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Button(role: .destructive) {
                registerDeletedBatch(store.deleteEntries(ids: selectedEntryIDs))
                endSelection()
            } label: {
                Label(deleteButtonTitle, systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedEntryIDs.isEmpty)
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .shadow(color: .black.opacity(0.10), radius: 18, y: 8)
    }

    private var undoBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .font(.headline.weight(.bold))
                .foregroundStyle(.red)

            Text(undoMessage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Spacer()

            Button("Dismiss") {
                pendingUndo = nil
            }
            .buttonStyle(.bordered)
            .tint(Color.secondary)

            Button("Undo") {
                if let pendingUndo {
                    store.restoreDeletedBatch(pendingUndo)
                }
                self.pendingUndo = nil
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.sage)
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .shadow(color: .black.opacity(0.10), radius: 18, y: 8)
    }

    private var totalBar: some View {
        HStack {
            Text("Monthly Total")
                .font(.headline.weight(.semibold))
                .foregroundStyle(Color.sage)

            Spacer(minLength: 12)

            Text(amountText(for: store.monthlyTotal))
                .font(.largeTitle.weight(.bold))
                .minimumScaleFactor(0.75)
                .lineLimit(1)
                .foregroundStyle(.primary)
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .shadow(color: .black.opacity(0.10), radius: 18, y: 8)
    }

    private var deleteButtonTitle: String {
        selectedEntryIDs.count == 1 ? "Delete 1 Row" : "Delete \(selectedEntryIDs.count) Rows"
    }

    private var undoMessage: String {
        guard let pendingUndo else { return "" }
        return pendingUndo.count == 1 ? "Deleted 1 row" : "Deleted \(pendingUndo.count) rows"
    }

    private func amountText(for amount: Decimal?) -> String {
        guard let amount else { return "" }
        return amountFormatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }

    private func dateText(for date: Date?) -> String {
        guard let date else { return "" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    private func saveCustomField(_ field: CustomField) {
        let trimmed = customText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        switch field {
        case .category(let id):
            store.updateCategory(for: id, category: trimmed)
        case .place(let id):
            store.updatePlace(for: id, place: trimmed)
        }

        customField = nil
        customText = ""
    }

    private func beginSelection(with id: UUID) {
        swipedEntryID = nil
        isSelectingRows = true
        selectedEntryIDs.insert(id)
    }

    private func toggleSelection(for entry: SpendingEntry) {
        guard store.entries.contains(where: { $0.id == entry.id }) else { return }
        if selectedEntryIDs.contains(entry.id) {
            selectedEntryIDs.remove(entry.id)
        } else {
            selectedEntryIDs.insert(entry.id)
        }
    }

    private func endSelection() {
        isSelectingRows = false
        selectedEntryIDs.removeAll()
    }

    private func registerDeletedBatch(_ batch: DeletedSpendingBatch?) {
        guard let batch else { return }
        pendingUndo = batch
    }

    private var selectionDragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("spendingTable"))
            .onChanged { value in
                guard isSelectingRows else { return }
                selectRow(at: value.location)
            }
    }

    private func selectRow(at location: CGPoint) {
        for (id, frame) in rowFrames where frame.contains(location) {
            selectedEntryIDs.insert(id)
        }
    }
}

private struct SpendingRowView: View {
    let entry: SpendingEntry
    let categories: [String]
    let places: [String]
    let amountText: String
    let dateText: String
    let isSelecting: Bool
    let isSelected: Bool
    let canSelect: Bool
    let isSwipeOpen: Bool
    let onAmountTap: () -> Void
    let onCategorySelect: (String) -> Void
    let onCustomCategory: () -> Void
    let onPlaceSelect: (String) -> Void
    let onCustomPlace: () -> Void
    let onRowTap: () -> Void
    let onRowLongPress: () -> Void
    let onSwipeOpen: () -> Void
    let onSwipeClose: () -> Void
    let onDelete: () -> Void

    var body: some View {
        ZStack(alignment: .trailing) {
            if canSelect, !isSelecting {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 74)
                        .frame(maxHeight: .infinity)
                        .background(Color.red)
                }
                .buttonStyle(.plain)
            }

            rowContent
                .background(isSelected ? Color.sage.opacity(0.10) : Color.white)
                .offset(x: isSwipeOpen && !isSelecting ? -74 : 0)
                .animation(.snappy(duration: 0.2), value: isSwipeOpen)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onRowTap)
        .onLongPressGesture(minimumDuration: 0.35, perform: onRowLongPress)
        .gesture(swipeGesture)
    }

    private var rowContent: some View {
        HStack(spacing: 8) {
            if isSelecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isSelected ? Color.sage : .secondary)
                    .frame(width: 28)
                    .opacity(canSelect ? 1 : 0)
            }

            Text(dateText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(dateText.isEmpty ? .tertiary : .primary)
                .frame(width: 62, alignment: .leading)

            Button(action: onAmountTap) {
                Text(amountText.isEmpty ? "Enter" : amountText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(amountText.isEmpty ? Color.sage.opacity(0.62) : Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(Color.appBackground, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .frame(minWidth: 86)

            Menu {
                ForEach(categories, id: \.self) { category in
                    Button(category) {
                        onCategorySelect(category)
                    }
                }
                Divider()
                Button("Manual input...") {
                    onCustomCategory()
                }
            } label: {
                DropdownCell(text: entry.category.isEmpty ? "Select" : entry.category)
            }
            .frame(minWidth: 96)
            .buttonStyle(.plain)

            Menu {
                ForEach(places, id: \.self) { place in
                    Button(place) {
                        onPlaceSelect(place)
                    }
                }
                Divider()
                Button("Manual input...") {
                    onCustomPlace()
                }
            } label: {
                DropdownCell(text: entry.place.isEmpty ? "Select" : entry.place)
            }
            .frame(minWidth: 76)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 18)
            .onEnded { value in
                guard canSelect, !isSelecting else { return }
                if value.translation.width < -44, abs(value.translation.width) > abs(value.translation.height) {
                    onSwipeOpen()
                } else if value.translation.width > 24 {
                    onSwipeClose()
                }
            }
    }
}

private struct RowFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct NumberKeypadSheet: View {
    let initialAmount: Decimal?
    let onCancel: () -> Void
    let onSave: (Decimal) -> Void

    @State private var input: String

    init(initialAmount: Decimal?, onCancel: @escaping () -> Void, onSave: @escaping (Decimal) -> Void) {
        self.initialAmount = initialAmount
        self.onCancel = onCancel
        self.onSave = onSave
        self._input = State(initialValue: initialAmount.map { NSDecimalNumber(decimal: $0).stringValue } ?? "")
    }

    var body: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 42, height: 5)

            Text(input.isEmpty ? "$0" : "$\(input)")
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .center)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "delete.left"], id: \.self) { key in
                    KeypadButton(key: key) {
                        tap(key)
                    }
                }
            }

            HStack(spacing: 12) {
                Button("Cancel", action: onCancel)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.bordered)

                Button("Save") {
                    guard let decimal = Decimal(string: input), decimal > .zero else { return }
                    onSave(decimal)
                }
                .frame(maxWidth: .infinity)
                .buttonStyle(.borderedProminent)
                .tint(Color.sage)
                .disabled(Decimal(string: input) == nil || Decimal(string: input) == .zero)
            }
        }
        .padding(20)
    }

    private func tap(_ key: String) {
        switch key {
        case "delete.left":
            if !input.isEmpty {
                input.removeLast()
            }
        case ".":
            guard !input.contains(".") else { return }
            input = input.isEmpty ? "0." : input + "."
        default:
            guard decimalDigitsCount < 2 else { return }
            if input == "0" {
                input = key
            } else {
                input += key
            }
        }
    }

    private var decimalDigitsCount: Int {
        guard let decimalIndex = input.firstIndex(of: ".") else { return 0 }
        return input.distance(from: input.index(after: decimalIndex), to: input.endIndex)
    }
}

private struct KeypadButton: View {
    let key: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if key == "delete.left" {
                    Image(systemName: key)
                } else {
                    Text(key)
                }
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(Color.appBackground, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct CustomInputSheet: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title)
                .font(.title3.weight(.bold))

            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)

            HStack(spacing: 12) {
                Button("Cancel", action: onCancel)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.bordered)

                Button("Save", action: onSave)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.sage)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            Spacer()
        }
        .padding(20)
    }
}

private struct TableHeaderCell: View {
    let title: String
    let width: CGFloat?
    let minWidth: CGFloat?

    init(_ title: String, width: CGFloat? = nil, minWidth: CGFloat? = nil) {
        self.title = title
        self.width = width
        self.minWidth = minWidth
    }

    var body: some View {
        Text(title)
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color.sage)
            .frame(width: width, alignment: .leading)
            .frame(minWidth: minWidth, maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

private struct DropdownCell: View {
    let text: String

    var body: some View {
        let isPlaceholder = text == "Select"

        HStack(spacing: 4) {
            Text(text)
                .lineLimit(1)
                .font(.subheadline.weight(.medium))
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(isPlaceholder ? Color.sage.opacity(0.62) : Color.primary.opacity(0.72))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 9)
        .background(Color.appBackground, in: RoundedRectangle(cornerRadius: 10))
    }
}

private enum CustomField: Identifiable {
    case category(UUID)
    case place(UUID)

    var id: String {
        switch self {
        case .category(let id):
            "category-\(id.uuidString)"
        case .place(let id):
            "place-\(id.uuidString)"
        }
    }

    var title: String {
        switch self {
        case .category:
            "Manual Category"
        case .place:
            "Manual Place"
        }
    }

    var placeholder: String {
        switch self {
        case .category:
            "Type a category"
        case .place:
            "Type a store or place"
        }
    }
}

extension Color {
    static let appBackground = Color(red: 0.96, green: 0.95, blue: 0.91)
    static let sage = Color(red: 0.32, green: 0.48, blue: 0.39)
}

#Preview {
    ContentView()
}
