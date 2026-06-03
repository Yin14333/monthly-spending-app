# Monthly Spending App

A small SwiftUI iPhone app for monthly spending logs.

## Current behavior

- Editable saved banner text, defaulting to `A dollar saved is a dollar earned`.
- A spending table with `Date`, `Spending`, `Category`, and `Place`.
- Tap the next empty `Spending` slot to open a custom number-only keypad.
- Saving an amount automatically stamps the row with today's date.
- Category dropdown includes Grocery, Transportation, Restaurant, Entertainment, and Shopping.
- Place dropdown includes Weee, Costco, Safeway, Trader Joe's, Winco, and Other.
- Category and Place both include manual input, and custom values are remembered.
- Monthly total updates as entries are saved.
- Swipe a saved row left to reveal a row delete button.
- Long-press a saved row to enter selection mode, then tap or drag across rows to select multiple entries and delete them together.
- Deleted rows can be restored with the bottom undo bar.
- Tap the calendar button to open monthly insights with a trend bar chart, category ring chart, and place ring chart.

## Open in Xcode

Open `MonthlySpendingApp.xcodeproj`, select an iPhone simulator, and run the `MonthlySpendingApp` target.
