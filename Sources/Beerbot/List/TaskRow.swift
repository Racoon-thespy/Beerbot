import BeerbotCore
import SwiftUI

struct TaskRow: View {
    let row: ListRow
    let state: ListState
    @Binding var moving: UUID?

    private var item: ListedTask { row.item }
    private var isSelected: Bool { state.selected?.id == row.id }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.task.title)
                    .font(Paper.type(14.5))
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.needsDecision ? Paper.red : Paper.ink.opacity(item.isDone ? 0.6 : 1))
                    .lineLimit(2)
                if !details.isEmpty {
                    Text(details.joined(separator: " · "))
                        .font(Paper.type(12))
                        .foregroundStyle(isGoingFlat ? Paper.red : Paper.quiet)
                }
                if item.needsDecision {
                    HStack(spacing: 6) {
                        Button(Copy.doToday) { state.doToday(row) }.buttonStyle(BillButton(isMain: true))
                        Button(Copy.move) { moving = row.id }
                        Button(Copy.drop) { state.drop(row) }
                    }
                    .buttonStyle(BillButton())
                    .padding(.top, 5)
                }
            }
            Spacer(minLength: 0)
            Button { state.toggle(row) } label: {
                BeerTick(isOn: item.isDone).frame(width: 40, height: 40).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!row.canTick)
            .opacity(row.canTick ? 1 : 0.4)
            .accessibilityLabel(item.task.title)
            .accessibilityValue(item.isDone ? Copy.done : Copy.notDone)
            .accessibilityAddTraits(.isToggle)
        }
        .padding(.leading, 6)
        .padding(.vertical, 5)
        .background(isSelected ? Paper.beer.opacity(0.28) : .clear, in: .rect(cornerRadius: 6))
        .overlay(alignment: .bottom) { Perforation() }
        .contentShape(.rect)
        .onTapGesture { state.select(row) }
        .contextMenu {
            if !item.isDone {
                Button(Copy.doToday) { state.doToday(row) }
                Button(Copy.move) { moving = row.id }
                Button(Copy.drop) { state.drop(row) }
                Divider()
            }
            Toggle(Copy.personal, isOn: Binding { item.task.isPersonal } set: { state.setPersonal(row, $0) })
        }
        .popover(isPresented: Binding { moving == row.id } set: { if !$0 { moving = nil } }) {
            MoveView(today: state.app.day) { day in
                moving = nil
                state.move(row, to: day)
            }
        }
    }

    private var isGoingFlat: Bool {
        !item.isDone && (item.needsDecision || Decisions.age(of: item.task, on: state.app.day) >= 2)
    }

    private var details: [String] {
        let count = row.total > 1 ? [Copy.count(row.done, row.total)] : []
        return ListText.details(item, on: state.app.day) + count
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
