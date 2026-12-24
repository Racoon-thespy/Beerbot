import BeerbotCore
import SwiftUI

struct TaskRow: View {
    let row: ListRow
    let state: ListState
    @Binding var moving: UUID?

    private var item: ListedTask { row.item }
    private var isSelected: Bool { state.selected?.id == row.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.task.title)
                        .strikethrough(item.isDone)
                        .foregroundStyle(item.isDone ? .secondary : .primary)
                        .lineLimit(2)
                    if !details.isEmpty {
                        Text(details.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Button { state.toggle(row) } label: {
                    Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24))
                        .foregroundStyle(item.isDone ? TickStyle.done : TickStyle.open)
                        .frame(width: 40, height: 40)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(!row.canTick)
                .accessibilityLabel(item.task.title)
                .accessibilityValue(item.isDone ? Copy.done : Copy.notDone)
                .accessibilityAddTraits(.isToggle)
            }
            if item.needsDecision {
                HStack(spacing: 8) { actions }.buttonStyle(.glass).controlSize(.small)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 5)
        .background(isSelected ? AnyShapeStyle(.orange.opacity(0.18)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 12))
        .contentShape(.rect)
        .onTapGesture { state.select(row) }
        .contextMenu { if !item.isDone { actions } }
        .popover(isPresented: Binding { moving == row.id } set: { if !$0 { moving = nil } }) {
            MoveView(today: state.app.day) { day in
                moving = nil
                state.move(row, to: day)
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button(Copy.doToday) { state.doToday(row) }
        Button(Copy.move) { moving = row.id }
        Button(Copy.drop) { state.drop(row) }
    }

    private var details: [String] {
        let count = row.total > 1 ? [Copy.count(row.done, row.total)] : []
        return ListText.details(item, on: state.app.day) + count
    }

    private enum TickStyle {
        static let done = AnyShapeStyle(.orange)
        static let open = AnyShapeStyle(.secondary)
    }
}

/// Picks any day from tomorrow on.
private struct MoveView: View {
    let today: Day
    let onPick: (Day) -> Void
    @State private var date = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()

    var body: some View {
        VStack {
            DatePicker(Copy.move, selection: $date, in: (Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())..., displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            Button(Copy.move) { onPick(max(Day(date, in: .current), today.adding(days: 1))) }
                .keyboardShortcut(.defaultAction)
        }
        .padding()
    }
}
