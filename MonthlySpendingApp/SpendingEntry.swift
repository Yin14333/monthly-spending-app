import Foundation

struct SpendingEntry: Identifiable, Codable, Equatable {
    var id: UUID
    var date: Date?
    var amount: Decimal?
    var category: String
    var place: String

    init(
        id: UUID = UUID(),
        date: Date? = nil,
        amount: Decimal? = nil,
        category: String = "",
        place: String = ""
    ) {
        self.id = id
        self.date = date
        self.amount = amount
        self.category = category
        self.place = place
    }

    var hasAmount: Bool {
        amount != nil
    }
}
