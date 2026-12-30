import BeerbotCore
import SwiftUI

struct ListView: View {
    @Bindable var state: ListState
    let place: ListGeometry
    let onNewTask: () -> Void
    let onSettings: () -> Void
    let onClose: () -> Void

    @State private var moving: UUID?
    @State private var listHeight = 0.0
    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Shelf().zIndex(1)
            bill.padding(.horizontal, 9)
            Spacer(minLength: 0)
        }
        .frame(width: ListGeometry.size.width, height: ListGeometry.size.height)
        // He grows out of nothing but himself: everything starts at his feet.
        .scaleEffect(state.isOpen || reduceMotion ? 1 : 0.06, anchor: place.origin)
        .opacity(state.isOpen ? 1 : 0)
        .animation(state.isOpen ? .spring(duration: 0.42, bounce: 0.24) : .easeIn(duration: ListPanel.closing), value: state.isOpen)
        .environment(\.colorScheme, .light)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear {
            isFocused = true
            state.isOpen = true
        }
        .onKeyPress(phases: .down, action: keyPressed)
        .onExitCommand(perform: onClose)
    }

    private var bill: some View {
        Group {
            if let report = state.report { ReportView(state: state, report: report) } else { list }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 22)
        .background {
            TornPaper().fill(Paper.sheet).shadow(color: .black.opacity(0.28), radius: 12, y: 7)
        }
        .animation(.snappy, value: listHeight)
        .animation(.snappy, value: state.app.line)
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TabGlider(tab: $state.tab)
                Button(Copy.settings, systemImage: "gearshape", action: onSettings)
                    .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(Paper.quiet)
            }
            if let line = state.app.line {
                Text("\u{201C}\(line)\u{201D}")
                    .font(Paper.type(14)).foregroundStyle(Paper.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .id(line)
                    .transition(.opacity)
            }
            if state.totalCount > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Copy.count(state.doneCount, state.totalCount)).font(Paper.type(20, bold: true)).contentTransition(.numericText())
                    Text(Copy.left(state.totalCount - state.doneCount)).font(Paper.type(13)).foregroundStyle(Paper.quiet)
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine)
            }
            Perforation(opacity: 0.5).padding(.top, state.totalCount > 0 ? 0 : 12)
            ScrollViewReader { scroll in
                ScrollView {
                    lines
                        .onGeometryChange(for: Double.self) { $0.size.height } action: { listHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.never)
                // The bill is only as long as it has to be.
                .frame(height: min(listHeight, ListGeometry.longestList))
                .onChange(of: state.selected?.id) { _, id in if let id { scroll.scrollTo(id) } }
            }
            .clipped()
            if state.failed { Text(Copy.couldNotSave).font(Paper.type(12.5)).foregroundStyle(Paper.red).padding(.top, 8) }
            HStack {
                Button(action: onNewTask) { Label(Copy.newTask, systemImage: "plus").contentShape(.rect) }
                Spacer()
                if state.canUndo {
                    Button("\(Copy.dropped) · \(Copy.undo)") { state.undo() }.foregroundStyle(Paper.red)
                } else if state.tab == .week {
                    Button { withAnimation(.snappy) { state.openReport(nil) } } label: {
                        Text(Copy.report).underline().contentShape(.rect)
                    }
                }
            }
            .buttonStyle(.plain)
            .font(Paper.type(14))
            .padding(.top, 12)
        }
    }

    private var lines: some View {
        VStack(spacing: 0) {
            ForEach(state.rows) { TaskRow(row: $0, state: state, moving: $moving) }
            if state.rows.isEmpty { Text(state.emptyLine).font(Paper.type(14)).foregroundStyle(Paper.quiet).padding(.vertical, 24) }
            if state.tab == .today { events }
        }
        .animation(.snappy.delay(state.sinkDelay), value: state.rows.map(\.id))
        .id(state.tab)
        .transition(reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: state.movedForward ? .trailing : .leading).combined(with: .opacity),
            removal: .opacity))
    }

    @ViewBuilder private var events: some View {
        if !state.app.hasCalendarAccess {
            Button(Copy.showCalendar) { Task { try? await state.app.connectCalendar() } }
                .buttonStyle(.plain)
                .font(Paper.type(12.5))
                .underline()
                .foregroundStyle(Paper.quiet)
                .padding(.top, 10)
        } else if !state.app.events.isEmpty {
            Text(Copy.calendar).font(Paper.type(12, bold: true))
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10).padding(.leading, 6)
                .foregroundStyle(Paper.quiet)
            ForEach(state.app.events, id: \.self) { event in
                HStack(spacing: 8) {
                    Capsule().fill(.blue.opacity(0.5)).frame(width: 4, height: 18)
                    Text(event.title).font(Paper.type(13.5)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(event.isAllDay ? Copy.allDay : event.start.formatted(date: .omitted, time: .shortened)).font(Paper.type(12))
                    Button { state.accept(event) } label: {
                        Image(systemName: "plus.circle").font(.system(size: 18)).frame(width: 40, height: 30).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Copy.makeTask): \(event.title)")
                }
                .foregroundStyle(Paper.quiet)
                .padding(.leading, 6)
            }
        }
    }

    private func keyPressed(_ press: KeyPress) -> KeyPress.Result {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return .ignored }
        if state.report != nil {
            switch press.key {
            case .leftArrow: withAnimation(.snappy) { state.stepReport(-1) }
            case .rightArrow: withAnimation(.snappy) { state.stepReport(1) }
            default: return .ignored
            }
            return .handled
        }
        switch press.key {
        case .downArrow: state.selectNext(1)
        case .upArrow: state.selectNext(-1)
        case .leftArrow: withAnimation(.snappy) { state.stepTab(-1) }
        case .rightArrow: withAnimation(.snappy) { state.stepTab(1) }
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
