import HeatCore
import SwiftUI

// Small shared parts of the screens: the one main button of a page, and short dates.

/// "Today, 4:59 AM", "Yesterday, 6:10 PM", or "Dec 12, 2026 at 4:59 AM".
func shortDate(_ d: Date) -> String {
    let c = Calendar.current, time = d.formatted(date: .omitted, time: .shortened)
    if c.isDateInToday(d) { return "Today, \(time)" }
    if c.isDateInYesterday(d) { return "Yesterday, \(time)" }
    let sameYear = c.isDate(d, equalTo: Date(), toGranularity: .year)
    return d.formatted(sameYear ? .dateTime.weekday(.abbreviated).month(.abbreviated).day() : .dateTime.month(.abbreviated).day().year()) + ", \(time)"
}

/// The main action of a page: one filled button, as wide as the list. Give it a section of its own.
struct MainButton: View {
    let title: String, symbol: String
    var detail: String?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                HStack(spacing: 8) { Image(systemName: symbol).accessibilityHidden(true); Text(title).multilineTextAlignment(.center) }.font(.headline)
                if let detail { Text(detail).font(.subheadline).multilineTextAlignment(.center) }
            }
            .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 20)).controlSize(.large).tint(Palette.accentFill)
        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
    }
}

/// A row with a title and one line of detail. The colours stay the text colours, also inside a button.
struct TitleRow: View {
    @Environment(\.dynamicTypeSize) private var large
    let title: String, detail: String
    var lines: Int? = 2
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline).foregroundStyle(Color.primary)
            Text(detail).font(.subheadline).foregroundStyle(Color.secondary).lineLimit(large.isAccessibilitySize ? nil : lines)
        }
    }
}

extension View {
    /// A tap on a number field selects the old number, so that typing replaces it (a "7" in front of a "5" made 75 repetitions).
    func numbersAreReplaced() -> some View {
        onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { n in
            guard let f = n.object as? UITextField, f.keyboardType == .decimalPad || f.keyboardType == .numberPad else { return }
            DispatchQueue.main.async { f.selectedTextRange = f.textRange(from: f.beginningOfDocument, to: f.endOfDocument) }
        }
    }
}
