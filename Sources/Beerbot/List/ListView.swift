import BeerbotCore
import SwiftUI

struct ListView: View {
    @Bindable var state: ListState
    let barrel: Clip
    let onNewTask: () -> Void
    let onSettings: () -> Void
    let onClose: () -> Void

    @State private var moving: UUID?
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Picker("", selection: $state.tab) {
                    Text(Copy.today).tag(ListState.Tab.today)
                    Text(Copy.week).tag(ListState.Tab.week)
                    Text(Copy.month).tag(ListState.Tab.month)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Button(Copy.settings, systemImage: "gearshape", action: onSettings).labelStyle(.iconOnly).buttonStyle(.plain)
            }
            if state.tab == .week { BarrelView(art: barrel, level: state.level) }
            if state.tab != .month {
                Text(Copy.count(state.doneCount, state.totalCount))
                    .font(.title3.weight(.semibold))
                    .accessibilityLabel(state.tab == .today ? Copy.mug : Copy.barrel)
                    .accessibilityValue("\(Copy.count(state.doneCount, state.totalCount)), \(state.level.formatted(.percent.precision(.fractionLength(0))))")
            }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(state.rows) { TaskRow(row: $0, state: state, moving: $moving) }
                        if state.rows.isEmpty { Text(Copy.nothingHere).foregroundStyle(.secondary).padding(.vertical, 24) }
                        if state.tab == .today { events }
                    }
                }
                .onChange(of: state.selected?.id) { _, id in if let id { scroll.scrollTo(id) } }
            }
            if state.failed { Text(Copy.couldNotSave).font(.callout).foregroundStyle(.red) }
            HStack {
                Button(Copy.newTask, systemImage: "plus", action: onNewTask)
                Spacer()
                if state.canUndo { Button("\(Copy.dropped) · \(Copy.undo)") { state.undo() } }
            }
            .buttonStyle(.glass)
        }
        .padding(14)
        .frame(width: 340, height: 500)
        .glassEffect(in: .rect(cornerRadius: 24))
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(phases: .down, action: keyPressed)
        .onExitCommand(perform: onClose)
        .animation(.snappy, value: state.rows)
    }

    @ViewBuilder private var events: some View {
        if !state.app.hasCalendarAccess {
            Button(Copy.showCalendar) { Task { try? await state.app.connectCalendar() } }
                .buttonStyle(.link)
                .padding(.top, 10)
        } else if !state.app.events.isEmpty {
            Text(Copy.calendar).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10).padding(.leading, 12)
            ForEach(state.app.events) { event in
                HStack {
                    Text(event.title).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(event.isAllDay ? Copy.allDay : event.start.formatted(date: .omitted, time: .shortened)).font(.caption)
                    Button { state.accept(event) } label: {
                        Image(systemName: "plus.circle").font(.system(size: 20)).frame(width: 40, height: 32).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Copy.makeTask): \(event.title)")
                }
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .padding(.trailing, 4)
            }
        }
    }

    private func keyPressed(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
        switch press.key {
        case .downArrow: state.selectNext(1)
        case .upArrow: state.selectNext(-1)
        default:
            guard let row = state.selected else { return .ignored }
            switch press.characters.lowercased() {
            case " ": state.toggle(row)
            case "d" where !row.item.isDone: state.doToday(row)
            case "m" where !row.item.isDone: moving = row.id
            case "x" where !row.item.isDone: state.drop(row)
            default: return .ignored
            }
        }
        return .handled
    }
}
