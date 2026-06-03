import Foundation
import Observation

struct DeletedSpendingBatch: Identifiable {
    let id = UUID()
    let items: [(index: Int, entry: SpendingEntry)]

    var count: Int {
        items.count
    }

    var entries: [SpendingEntry] {
        items.map { $0.entry }
    }
}

@Observable
final class SpendingStore {
    var bannerText: String {
        didSet { saveBannerText() }
    }

    var entries: [SpendingEntry] {
        didSet { saveEntries() }
    }

    var categories: [String] {
        didSet { saveCategories() }
    }

    var places: [String] {
        didSet { savePlaces() }
    }

    static let defaultCategories = [
        "Grocery",
        "Transportation",
        "Restaurant",
        "Entertainment",
        "Shopping"
    ]

    static let defaultPlaces = [
        "Weee",
        "Costco",
        "Safeway",
        "Trader Joe's",
        "Winco",
        "Other"
    ]

    private let defaults: UserDefaults
    private let bannerKey = "monthlySpending.bannerText"
    private let entriesKey = "monthlySpending.entries"
    private let categoriesKey = "monthlySpending.categories"
    private let placesKey = "monthlySpending.places"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.bannerText = defaults.string(forKey: bannerKey) ?? "A dollar saved is a dollar earned"
        self.entries = Self.decode([SpendingEntry].self, from: defaults.data(forKey: entriesKey)) ?? []
        self.categories = Self.decode([String].self, from: defaults.data(forKey: categoriesKey)) ?? Self.defaultCategories
        self.places = Self.decode([String].self, from: defaults.data(forKey: placesKey)) ?? Self.defaultPlaces
    }

    var visibleEntries: [SpendingEntry] {
        entries + [SpendingEntry()]
    }

    var monthlyTotal: Decimal {
        entries.reduce(Decimal.zero) { partial, entry in
            partial + (entry.amount ?? .zero)
        }
    }

    func updateAmount(for id: UUID, amount: Decimal) {
        if let index = entries.firstIndex(where: { $0.id == id }) {
            entries[index].amount = amount
            if entries[index].date == nil {
                entries[index].date = Date()
            }
        } else {
            entries.append(SpendingEntry(id: id, date: Date(), amount: amount))
        }
    }

    func updateCategory(for id: UUID, category: String) {
        upsertEntry(id: id) { entry in
            entry.category = category
        }
        addCategoryIfNeeded(category)
    }

    func updatePlace(for id: UUID, place: String) {
        upsertEntry(id: id) { entry in
            entry.place = place
        }
        addPlaceIfNeeded(place)
    }

    @discardableResult
    func deleteEntry(id: UUID) -> DeletedSpendingBatch? {
        deleteEntries(ids: [id])
    }

    @discardableResult
    func deleteEntries(ids: Set<UUID>) -> DeletedSpendingBatch? {
        guard !ids.isEmpty else { return nil }
        let deletedItems = entries.enumerated()
            .filter { ids.contains($0.element.id) }
            .map { (index: $0.offset, entry: $0.element) }

        guard !deletedItems.isEmpty else { return nil }

        entries.removeAll { ids.contains($0.id) }
        return DeletedSpendingBatch(items: deletedItems)
    }

    func restoreDeletedBatch(_ batch: DeletedSpendingBatch) {
        for item in batch.items.sorted(by: { $0.index < $1.index }) {
            let insertionIndex = min(item.index, entries.count)
            entries.insert(item.entry, at: insertionIndex)
        }
    }

    func addCategoryIfNeeded(_ category: String) {
        let trimmed = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !categories.contains(trimmed) else { return }
        categories.append(trimmed)
    }

    func addPlaceIfNeeded(_ place: String) {
        let trimmed = place.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !places.contains(trimmed) else { return }
        places.append(trimmed)
    }

    private func upsertEntry(id: UUID, update: (inout SpendingEntry) -> Void) {
        if let index = entries.firstIndex(where: { $0.id == id }) {
            update(&entries[index])
        } else {
            var entry = SpendingEntry(id: id)
            update(&entry)
            entries.append(entry)
        }
    }

    private func saveBannerText() {
        defaults.set(bannerText, forKey: bannerKey)
    }

    private func saveEntries() {
        defaults.set(Self.encode(entries), forKey: entriesKey)
    }

    private func saveCategories() {
        defaults.set(Self.encode(categories), forKey: categoriesKey)
    }

    private func savePlaces() {
        defaults.set(Self.encode(places), forKey: placesKey)
    }

    private static func encode<T: Encodable>(_ value: T) -> Data? {
        try? JSONEncoder().encode(value)
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data?) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
